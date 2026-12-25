# Gateway API on EKS

Two apps behind one ALB, using Gateway API and the AWS Load Balancer Controller.

**Reference:** [AWS Load Balancer Controller adds general availability support for Kubernetes Gateway API](https://aws.amazon.com/blogs/networking-and-content-delivery/aws-load-balancer-controller-adds-general-availability-support-for-kubernetes-gateway-api/) (AWS blog). The blog uses `gateway.k8s.aws/v1beta1`, which is now deprecated. This repo uses `gateway.k8s.aws/v1`.

| Component | Version |
|---|---|
| EKS | 1.37 |
| AWS Load Balancer Controller | v3.8.0 |
| Gateway API CRDs | v1.6.0 (the version this controller is built for, not the latest) |

## Prerequisites

- EKS cluster is running and `kubectl` is connected to it
- `aws`, `eksctl` and `git` are installed
- Issued ACM certificate for `*.daws92s.store` in the same region. The controller finds it using the Gateway hostname, so there is no ARN in the files
- Public subnets have the tag `kubernetes.io/role/elb=1`

Using your own domain? Change `daws92s.store` in `platform/03-gateway.yaml`, `05-app1.yaml` and `06-app2.yaml`.

## Files

| File | Creates |
|---|---|
| `platform/01-gateway-class.yaml` | `roboshop` namespace and GatewayClass: which controller to use |
| `platform/02-alb-config.yaml` | LoadBalancerConfiguration: ALB and listener settings |
| `platform/03-gateway.yaml` | Gateway: the ALB and its listeners |
| `platform/04-http-https.yaml` | HTTPRoute: redirects HTTP to HTTPS |
| `05-app1.yaml` | app1 Deployment, Service, TargetGroupConfiguration, HTTPRoute |
| `06-app2.yaml` | app2 Deployment, Service, TargetGroupConfiguration, HTTPRoute |

```
GatewayClass  <──  Gateway  ──>  LoadBalancerConfiguration
                      ▲
                  HTTPRoute  ──>  Service  ──>  Pods
                                     ▲
                          TargetGroupConfiguration
```

## 1. Set variables

```bash
export CLUSTER=roboshop-dev      # your cluster name
export REGION=us-east-1
export ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
echo $ACCOUNT
```

## 2. IAM permissions for the controller

```bash
eksctl utils associate-iam-oidc-provider --region $REGION --cluster $CLUSTER --approve

curl -o iam-policy.json https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v3.8.0/docs/install/iam_policy.json

aws iam create-policy \
  --policy-name AWSLoadBalancerControllerIAMPolicy \
  --policy-document file://iam-policy.json
```

Only if you get `EntityAlreadyExists`, the policy is there from an old cluster. Update it:

```bash
aws iam create-policy-version --set-as-default \
  --policy-arn arn:aws:iam::$ACCOUNT:policy/AWSLoadBalancerControllerIAMPolicy \
  --policy-document file://iam-policy.json
```

Create the ServiceAccount:

```bash
eksctl create iamserviceaccount \
  --cluster=$CLUSTER \
  --region $REGION \
  --namespace=kube-system \
  --name=aws-load-balancer-controller \
  --attach-policy-arn=arn:aws:iam::$ACCOUNT:policy/AWSLoadBalancerControllerIAMPolicy \
  --override-existing-serviceaccounts \
  --approve
```

## 3. Install the Gateway API CRDs

Do this before installing the controller. The controller looks for these CRDs only when it starts.

```bash
kubectl apply --server-side -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.6.0/standard-install.yaml
```

## 4. Install Helm

Skip this if `helm version` works.

```bash
curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3
chmod 700 get_helm.sh
./get_helm.sh
```

## 5. Install the AWS Load Balancer Controller

```bash
helm repo add eks https://aws.github.io/eks-charts
helm repo update

helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --version 3.8.0 \
  --set clusterName=$CLUSTER \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller
```

Verify:

```bash
kubectl -n kube-system rollout status deploy aws-load-balancer-controller
kubectl api-resources | grep -E 'NAME|gateway'

# This should print nothing. If it prints a line, that line names the missing CRDs
kubectl -n kube-system logs -l app.kubernetes.io/name=aws-load-balancer-controller --tail=-1 | grep "Disabling ALBGatewayAPI"
```

## 6. Create the Gateway

```bash
git clone https://github.com/92s-org/k8s-gateway.git
cd k8s-gateway

kubectl apply -f platform/
kubectl get gatewayclass                      # ACCEPTED = True
kubectl -n roboshop get gateway roboshop -w   # wait for ADDRESS and PROGRAMMED = True, then Ctrl+C
```

## 7. Deploy the apps

```bash
kubectl apply -f 05-app1.yaml
kubectl apply -f 06-app2.yaml

kubectl -n roboshop get deploy,svc,pods,targetgroupconfiguration,httproute
kubectl -n roboshop describe httproute app1   # Accepted and ResolvedRefs = True
kubectl -n roboshop describe httproute app2
```

## 8. DNS

Get the ALB address:

```bash
kubectl -n roboshop get gateway roboshop -o jsonpath='{.status.addresses[0].value}{"\n"}'
```

In Route 53, create alias A records for `app1.daws92s.store` and `app2.daws92s.store` pointing to this ALB.

## 9. Test

```bash
curl https://app1.daws92s.store
curl https://app2.daws92s.store
curl -I http://app1.daws92s.store     # 301 to https
```

## Troubleshooting

`kubectl apply` does not show these errors. Check the status and the controller logs:

```bash
kubectl -n roboshop describe gateway roboshop
kubectl -n roboshop describe httproute app1
kubectl -n kube-system logs -l app.kubernetes.io/name=aws-load-balancer-controller --tail=50
```

| Problem | Reason |
|---|---|
| Gateway has no ADDRESS | Subnets not tagged, IAM permission missing, or no matching ACM certificate. The logs show which one |
| Nothing happens at all | CRDs were installed after the controller. Run `kubectl -n kube-system rollout restart deploy aws-load-balancer-controller` |
| `NoMatchingListenerHostname` | App hostname does not match the Gateway hostname `*.daws92s.store` |
| Port 80 or 443 not on the ALB | No HTTPRoute is attached to that listener |
| `TargetGroup port is empty` | The service has no TargetGroupConfiguration with `targetType: ip` |
| 404 | Host or path does not match any HTTPRoute |
| 500 | Service name or port in `backendRefs` is wrong |
| 503 | Service has no healthy pods |

## Cleanup

Follow this order. The controller deletes the ALB, so if you remove the controller first, the ALB stays in AWS and the Gateway gets stuck in deletion.

### 1. Delete the apps and the Gateway

```bash
kubectl delete -f 05-app1.yaml -f 06-app2.yaml
kubectl delete -f platform/04-http-https.yaml
kubectl delete -f platform/03-gateway.yaml        # deletes the ALB, wait for it
kubectl delete -f platform/02-alb-config.yaml
kubectl delete -f platform/01-gateway-class.yaml  # also deletes the roboshop namespace and everything in it
```

Check that the ALB is gone in the AWS console, and delete the Route 53 records.

### 2. Uninstall the controller

If the cluster has other Ingress or Gateway resources, delete them first.

```bash
helm uninstall aws-load-balancer-controller -n kube-system
```

### 3. Delete the ServiceAccount

This deletes the ServiceAccount and its IAM role. Set the variables from step 1 of the setup again if this is a new terminal.

```bash
eksctl delete iamserviceaccount \
  --cluster=$CLUSTER \
  --region $REGION \
  --namespace=kube-system \
  --name=aws-load-balancer-controller \
  --wait
```

### 4. Delete the CRDs (optional)

`helm uninstall` does not delete CRDs. This also deletes every resource of these types in the cluster. Skip it if you are going to delete the cluster.

```bash
kubectl delete -f https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v3.8.0/helm/aws-load-balancer-controller/crds/gateway-crds.yaml
kubectl delete -f https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v3.8.0/helm/aws-load-balancer-controller/crds/crds.yaml
kubectl delete -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.6.0/standard-install.yaml
```

### 5. Delete the IAM policy (optional)

Keep it if another cluster uses it, or if you will create the cluster again.

```bash
aws iam delete-policy --policy-arn arn:aws:iam::$ACCOUNT:policy/AWSLoadBalancerControllerIAMPolicy
```

If you get `DeleteConflict`, the policy has old versions. List them, delete each one that is not the default, and run the command again:

```bash
aws iam list-policy-versions --policy-arn arn:aws:iam::$ACCOUNT:policy/AWSLoadBalancerControllerIAMPolicy
aws iam delete-policy-version --version-id v1 \
  --policy-arn arn:aws:iam::$ACCOUNT:policy/AWSLoadBalancerControllerIAMPolicy
```

### Verification
```bash
kubectl apply -f platform/01-gateway-class.yaml
kubectl get gatewayclass
kubectl apply -f platform/02-alb-config.yaml
kubectl apply -f platform/03-gateway.yaml
kubectl get gateway -n roboshop
kubectl apply -f platform/04-http-https.yaml
kubectl apply -f 05-app1.yaml
r53 records *.nirupadevops.online/
https://app1.nirupadevops.online/ - Hi, I am from APP-1
https://app2.nirupadevops.online/ - Hi, I am from APP-2
```
