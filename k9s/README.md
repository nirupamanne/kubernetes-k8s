# K9s – Kubernetes CLI Management Tool

## 1. What is K9s?

K9s is a terminal-based UI tool used to manage and monitor Kubernetes clusters.

It provides an interactive interface to work with Kubernetes resources without executing multiple `kubectl` commands.

### Features of K9s

- Monitor Kubernetes Pods, Nodes, Deployments, and Services.
- View application container logs.
- Access container shells.
- Check resource configurations and YAML files.
- Monitor namespaces and cluster resources.
- Troubleshoot application issues.
- Manage Kubernetes resources directly from the terminal.

## 2. Prerequisites

Before installing K9s, make sure the following tools are available:

- AWS CLI
- kubectl
- Access to an EKS cluster
- Valid Kubernetes kubeconfig

Verify kubectl:

```bash
kubectl version --client
```

Check the current Kubernetes context:

```bash
kubectl config current-context
```

Verify cluster connectivity:

```bash
kubectl get nodes
```

## 3. Install K9s on Amazon Linux 2023

Connect to your EC2 workstation using SSH.

### Step 1: Check system architecture

```bash
uname -m
```

For an x86_64 EC2 instance, the output should be:

```text
x86_64
```

### Step 2: Install K9s

Use the official Webi installation method:

```bash
curl -sS https://webinstall.dev/k9s | bash
```

### Step 3: Configure PATH

If the K9s command is not found, add its installation directory to PATH:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

Make the PATH configuration permanent:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
```

Reload the shell configuration:

```bash
source ~/.bashrc
```

### Step 4: Verify K9s installation

```bash
k9s version
```

If the version information is displayed, K9s is installed successfully.

## 4. Launch K9s

Before launching K9s, verify your EKS cluster connection:

```bash
kubectl get nodes
```

Start K9s:

```bash
k9s
```

K9s will connect to the Kubernetes cluster configured in your current kubeconfig context.

To start K9s in a specific namespace:

```bash
k9s -n roboshop
```

To start in read-only mode:

```bash
k9s --readonly
```

## 5. Useful K9s Shortcuts

### General Navigation

| Shortcut | Description |
|---|---|
| `?` | Display help and keyboard shortcuts |
| `:` | Enter command mode |
| `Esc` | Go back to the previous view |
| `q` | Quit K9s |
| `Ctrl + C` | Exit K9s |
| `Ctrl + A` | Display available resource aliases |
| `Enter` | Open the selected resource |

### Kubernetes Resource Navigation

| Command | Description |
|---|---|
| `:pods` | Display Pods |
| `:nodes` | Display Nodes |
| `:deployments` | Display Deployments |
| `:services` | Display Services |
| `:namespaces` | Display Namespaces |
| `:ingresses` | Display Ingress resources |
| `:pvc` | Display PersistentVolumeClaims |
| `:pv` | Display PersistentVolumes |
| `:secrets` | Display Secrets |
| `:configmaps` | Display ConfigMaps |
| `:svc` | Display Services using short name |
| `:ns` | Display Namespaces using short name |

### Pod Troubleshooting Shortcuts

| Shortcut | Description |
|---|---|
| `d` | Describe selected resource |
| `l` | View container logs |
| `p` | View previous container logs |
| `y` | View resource YAML |
| `s` | Open shell inside a Pod |
| `a` | Attach to a container |
| `e` | Edit selected resource |
| `/` | Filter resources |
| `Ctrl + R` | Refresh or reload the view |

### Resource Management Shortcuts

| Shortcut | Description |
|---|---|
| `Ctrl + D` | Delete selected resource (confirmation required) |
| `Ctrl + K` | Forcefully kill selected resource |
| `r` | Restart selected Deployment, DaemonSet, or StatefulSet |
| `f` | View port-forward information |
| `Shift + F` | Port-forward selected resource |
| `Ctrl + S` | Save resources to a file |

**Important:** Be careful when using delete, kill, edit, and restart shortcuts because they can modify running Kubernetes resources.

## 6. Useful K9s Commands

### View Pods

```bash
:pods
```

### View Deployments

```bash
:deployments
```

### View Services

```bash
:services
```

### View Nodes

```bash
:nodes
```

### View Namespaces

```bash
:namespaces
```

### View Pods in Roboshop Namespace

```bash
:pods roboshop
```

### Filter Pods

Press `/` and enter the Pod name or filter expression.

## 7. Troubleshooting Using K9s

K9s helps troubleshoot Kubernetes workloads quickly.

### Check Pod Status

```bash
:pods
```

Look for statuses such as:

- Running
- Pending
- CrashLoopBackOff
- ImagePullBackOff
- Error

### View Pod Logs

Select a Pod and press:

```text
l
```

### Describe a Pod

Select a Pod and press:

```text
d
```

### View Pod YAML

Select a Pod and press:

```text
y
```

### Access Pod Shell

Select a Pod and press:

```text
s
```

This opens a shell if the selected container supports it.

## 8. K9s vs kubectl

| kubectl | K9s |
|---|---|
| Command-line based | Interactive terminal UI |
| Uses commands to list resources | Displays resources interactively |
| Use `kubectl get pods` | Use `:pods` |
| Use `kubectl logs` | Select Pod and press `l` |
| Use `kubectl describe pod` | Select Pod and press `d` |
| Use `kubectl get nodes` | Use `:nodes` |

## 9. Benefits of K9s

1. Easy Kubernetes cluster monitoring.
2. Faster troubleshooting.
3. Real-time resource monitoring.
4. Easy access to Pod logs.
5. Quick navigation between Kubernetes resources.
6. Reduces repetitive kubectl commands.
7. Helps DevOps engineers manage Kubernetes workloads efficiently.

## 10. Official Documentation

- K9s GitHub: https://github.com/derailed/k9s
- K9s Documentation: https://k9scli.io/
- K9s Releases: https://github.com/derailed/k9s/releases

---

**Conclusion**

K9s is a powerful terminal-based Kubernetes management tool. It simplifies cluster monitoring, resource management, and troubleshooting through an interactive interface and useful keyboard shortcuts.