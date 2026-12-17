# AWS EKS Cluster Setup Using eksctl

## 1. Project Overview

In this project, we create an AWS EC2 instance and use it as a Kubernetes workstation.

We install the required tools (Docker, kubectl, eksctl, and AWS CLI) and use the workstation to create an Amazon EKS cluster.

### Architecture Flow

EC2 Instance (Kubernetes Workstation)
↓
Install Docker, kubectl, eksctl and AWS CLI
↓
Configure AWS Credentials
↓
Create EKS Cluster using eksctl
↓

EKS Cluster with EC2 Worker Nodes

---
<img width="960" height="564" alt="2026-12-10" src="https://github.com/user-attachments/assets/7f966fe2-3f03-4a7a-86ff-25156ff4a120" />

## 2. Create an EC2 Instance

First, log in to the AWS Management Console and open the EC2 service.

Click **Launch Instance** and provide the following details.

| Configuration | Value |
|---|---|
| Name | kubernetes-workstation |
| AMI | ami-0055977a6e828a4f4 |
| Instance Type | t3.micro |
| Key Pair | default |
| Security Group | docker-sg |
| Inbound SSH | Port 22 |
| Inbound HTTP | Port 80 |
| Storage | 50 GB |

**Note:** Increase the storage if required. Restrict SSH access to your own IP address.

Finally, click **Launch Instance**.

## 3. Connect to the EC2 Instance

Once the instance is running, copy its Public IP address.

Connect to the instance using SSH:

```bash
ssh -i default.pem ec2-user@PUBLIC_IP
```

Replace `default.pem` with your actual private key file.

## 4. Increase the Disk Space

Before installing Docker, increase the available disk space if required.

Check the existing disk space:

```bash
df -h
lsblk
```

### Extend the partition and logical volume

```bash
growpart /dev/nvme0n1 4
```

Extend the logical volume by 30 GB:

```bash
lvextend -r -L +30G /dev/mapper/RootVG-varVol
```

Resize the XFS filesystem:

```bash
xfs_growfs /var
```

Verify the available space:

```bash
df -h
```

**Note:** These commands depend on your actual partition and LVM configuration. Verify the disk layout and available free space before executing them.

## 5. Install Docker

First, install the required DNF plugin:

```bash
dnf -y install dnf-plugins-core
```

Add the Docker repository:

```bash
dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo
```

Install Docker:

```bash
dnf install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin -y
```

Start Docker:

```bash
systemctl start docker
```

Enable Docker to start automatically after reboot:

```bash
systemctl enable docker
```

Add the ec2-user to the Docker group:

```bash
usermod -aG docker ec2-user
```

Verify Docker:

```bash
docker --version
```

**Note:** Log out and log in again for the Docker group permission to take effect.

## 6. Install eksctl

eksctl is a command-line tool used to create and manage Amazon EKS clusters.

First, identify the system architecture:

```bash
ARCH=$(uname -m | sed 's/x86_64/amd64/' | sed 's/aarch64/arm64/')
```

Identify the platform:

```bash
PLATFORM=$(uname -s)_$ARCH
```

Download eksctl:

```bash
curl -sLO "https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_$PLATFORM.tar.gz"
```

Extract the downloaded file:

```bash
tar -xzf eksctl_$PLATFORM.tar.gz -C /tmp && rm eksctl_$PLATFORM.tar.gz
```

Move eksctl to the system binary directory:

```bash
sudo install -m 0755 /tmp/eksctl /usr/local/bin && rm /tmp/eksctl
```

If the terminal asks for confirmation while removing files, enter `y` and press Enter.

### Verify eksctl installation

```bash
eksctl version
```

Expected output (example):

```text
0.234.0
```

## 7. Install kubectl

kubectl is a command-line tool used to communicate with the Kubernetes cluster.

Download kubectl:

```bash
curl -O https://s3.us-west-2.amazonaws.com/amazon-eks/1.36.2/2026-07-05/bin/linux/amd64/kubectl
```

Give executable permission:

```bash
chmod +x ./kubectl
```

Move kubectl to the system binary directory:

```bash
mv kubectl /usr/local/bin/kubectl
```

### Verify kubectl installation

```bash
kubectl version --client
```

Expected output (example):

```text
Client Version: v1.36.2-eks-8f14419
Kustomize Version: v5.8.1
```

## 8. Configure AWS CLI

AWS CLI allows us to communicate with AWS services from the workstation.

Run:

```bash
aws configure
```

Provide the following details:

```text
AWS Access Key ID: YOUR_ACCESS_KEY
AWS Secret Access Key: YOUR_SECRET_KEY
Default region name: us-east-1
Default output format: json
```

Use your own AWS credentials. Never store actual credentials in this README or GitHub.

### Verify AWS configuration

```bash
aws sts get-caller-identity
```

This command displays the AWS account and IAM identity associated with your configuration.

**Security recommendation:** Prefer attaching an IAM role to the EC2 workstation instead of storing long-lived AWS access keys.

## 9. Create the EKS Cluster Configuration

Create a configuration file:

```bash
vim eksctl.yaml
```

Add your EKS cluster configuration details in this YAML file.

Save and exit:

```text
:wq
```

Make sure the cluster configuration contains the required cluster name, AWS region, Kubernetes version and node group settings.

## 10. Create the EKS Cluster

Run the following command:

```bash
eksctl create cluster --config-file=eksctl.yaml
```

eksctl will automatically:

1. Read the cluster configuration file.
2. Create the required AWS infrastructure.
3. Create the EKS control plane.
4. Create the worker node group.
5. Configure the cluster access.

Cluster creation may take approximately 15 minutes or longer, depending on the configuration.

## 11. Verify the EKS Cluster

After successful cluster creation, check the cluster nodes:

```bash
kubectl get nodes
```

Check the Kubernetes pods:

```bash
kubectl get pods -A
```

Check the EKS clusters:

```bash
eksctl get cluster
```

If the worker nodes show `Ready`, your Kubernetes cluster is ready to use.

---

## 12. Final Workflow

The complete process is:

1. Create an EC2 instance.
2. Connect to the instance using SSH.
3. Increase disk space.
4. Install Docker.
5. Install eksctl.
6. Install kubectl.
7. Configure AWS CLI.
8. Create the eksctl.yaml configuration file.
9. Create the EKS cluster.
10. Verify the cluster and worker nodes.

## Conclusion

In this project, we created an AWS EC2 instance and configured it as a Kubernetes workstation. We installed Docker, kubectl, eksctl and AWS CLI. Finally, we used eksctl to create an Amazon EKS cluster and kubectl to verify the Kubernetes worker nodes.

This workstation can now be used for deploying and managing containerized applications on AWS EKS.
