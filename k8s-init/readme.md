# Kubernetes Init Containers and External Secrets Operator (ESO)

## 1. Init Containers

### What are Init Containers?

Init containers are special containers in Kubernetes that run before the main application container starts.

They are mainly used to perform initialization tasks and verify that the application is ready to run.

- We can configure multiple init containers in a Pod.
- Init containers execute sequentially, one after another.
- Each init container must complete successfully before the next init container starts.
- The main application container starts only after all init containers complete successfully.
- If an init container fails, Kubernetes retries it according to the Pod's restart policy. The main application container will not start until initialization succeeds.

### Example: Shipping Service

The Shipping service depends on MySQL. Before starting the Shipping application, we should make sure that MySQL is running and accessible.

We can use an init container to check the MySQL dependency.

### Common Use Cases of Init Containers

1. **Checking Dependencies:** Verify that dependent services such as MySQL, MongoDB, or RabbitMQ are available before starting the application.
2. **Database Migrations:** Execute database migration scripts before starting the main application.
3. **Downloading Files:** Download required configuration files, application dependencies, or other resources.
4. **Fetching Secrets:** Retrieve required secrets from an external secret management system before starting the application.

### Advantages of Init Containers

- Ensure application dependencies are ready before application startup.
- Separate initialization tasks from the main application logic.
- Help keep the main application container lightweight.
- Avoid installing unnecessary tools and utilities inside the main application container.

---

## 2. External Secrets Operator (ESO) for EKS

### What is External Secrets Operator?

External Secrets Operator (ESO) is a Kubernetes operator that retrieves secrets from external secret management systems, such as:

- AWS Secrets Manager
- AWS Systems Manager Parameter Store
- HashiCorp Vault
- Azure Key Vault
- Google Secret Manager

ESO synchronizes secrets from these external providers and creates Kubernetes Secrets.

### Why Do We Need ESO?

Kubernetes Secrets are Base64-encoded by default. Base64 encoding is not encryption.

Therefore, storing sensitive credentials directly in Kubernetes YAML files and pushing them to GitHub is not recommended.

Instead, we can store sensitive information in AWS Secrets Manager and use ESO to synchronize those values into Kubernetes Secrets.

### ESO Workflow

1. Store application credentials in AWS Secrets Manager.
2. Configure IAM permissions to allow access to the required secret.
3. Create an IAM service account for ESO or the application, depending on the authentication design.
4. Install External Secrets Operator in the EKS cluster.
5. Configure SecretStore or ClusterSecretStore.
6. Create an ExternalSecret resource.
7. ESO retrieves the secret from AWS Secrets Manager.
8. ESO creates or updates the corresponding Kubernetes Secret.
9. Applications consume the Kubernetes Secret.

### 3. Create IAM Policy

Create an IAM policy named:

`roboshop-mysql-secret-reader`

Policy ARN:

`arn:aws:iam::160885265516:policy/roboshop-mysql-secret-reader`

This policy provides permission to read the required MySQL secret from AWS Secrets Manager.

### 4. Create IAM Service Account

Run the following command to create an IAM service account for MySQL secret access:

```bash
eksctl create iamserviceaccount \
  --cluster=roboshop-dev \
  --namespace=roboshop \
  --name=mysql-secret-reader \
  --attach-policy-arn=arn:aws:iam::160885265516:policy/roboshop-mysql-secret-reader \
  --override-existing-serviceaccounts \
  --region us-east-1 \
  --approve
```

**Command explanation:**

| Parameter | Description |
|---|---|
| `--cluster` | EKS cluster name |
| `--namespace` | Kubernetes namespace |
| `--name` | IAM service account name |
| `--attach-policy-arn` | IAM policy attached to the service account |
| `--override-existing-serviceaccounts` | Allows eksctl to update an existing service account |
| `--region` | AWS region |
| `--approve` | Automatically approves the creation |

### 5. Install External Secrets Operator Using Helm

Add the External Secrets Helm repository:

```bash
helm repo add external-secrets https://charts.external-secrets.io
```

Update the Helm repositories:

```bash
helm repo update
```

Install External Secrets Operator:

```bash
helm install external-secrets external-secrets/external-secrets \
  -n external-secrets \
  --create-namespace \
  --set installCRDs=true
```

**Command explanation:**

- `helm install`: Installs the Helm chart.
- `external-secrets`: Helm release name.
- `external-secrets/external-secrets`: Chart name.
- `-n external-secrets`: Installs it in the external-secrets namespace.
- `--create-namespace`: Creates the namespace if it does not exist.
- `--set installCRDs=true`: Installs the required Custom Resource Definitions.

### 6. Verify External Secrets Operator Installation

Check the pods:

```bash
kubectl get pods -n external-secrets
```

Check the installed CRDs:

```bash
kubectl get crds | grep external-secrets
```

Check the Helm release:

```bash
helm list -n external-secrets
```

### 7. Delete IAM Service Account (Cleanup)

If you want to delete the IAM service account created earlier, run:

```bash
eksctl delete iamserviceaccount \
  --cluster=roboshop-dev \
  --namespace=roboshop \
  --name=mysql-secret-reader \
  --region us-east-1
```
---

## 8. Final Summary

| Component | Purpose |
|---|---|
| Init Containers | Perform initialization tasks before the main application starts |
| AWS Secrets Manager | Securely stores application credentials |
| IAM Policy | Grants permission to access specific secrets |
| IAM Service Account | Provides an IAM identity to a Kubernetes workload |
| External Secrets Operator | Synchronizes external secrets into Kubernetes Secrets |
| Kubernetes Secret | Makes secret values available to application containers |
