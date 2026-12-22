#!/bin/sh
# eks-login.sh - log in/out of the RoboShop EKS cluster.
#
#   sh eks-login.sh login     # asks for AWS keys, assumes the trainee role
#   kubectl get pods          # works in the same shell
#   sh eks-login.sh status
#   sh eks-login.sh logout    # removes the session and restores ~/.kube/config
#
# How it works without changing your shell:
#   - Your long-term keys are used once to assume the role, then discarded.
#   - The temporary role credentials go to ~/.eks-login (mode 600) and expire
#     with the session.
#   - ~/.kube/config is replaced by a kubeconfig whose exec section points kubectl
#     at those credentials. Your old ~/.kube/config is backed up and restored
#     on logout.
#   - Only kubectl uses the role; 'aws' commands in your shell are unaffected.

# ---------- settings ----------
CLUSTER_NAME="roboshop-dev"
REGION="us-east-1"
ROLE_ARN="arn:aws:iam::476799888718:role/roboshop-eks-trainee"
#role_arn = arn:aws:iam::476799888718:role/roboshop-eks-trainee
DEFAULT_NAMESPACE="roboshop"
SESSION_DURATION=3600   # seconds; must not exceed the role's max session duration
# ------------------------------

SESSION_DIR="$HOME/.eks-login"
KUBE_CONFIG="$HOME/.kube/config"
KUBE_BACKUP="$HOME/.kube/config.before-eks-login"
PROFILE="eks-session"

err() { printf '\033[31mERROR:\033[0m %s\n' "$*" >&2; }
ok()  { printf '\033[32m✔\033[0m %s\n' "$*"; }
note(){ printf '\033[33m%s\033[0m\n' "$*"; }

# Run a command with ONLY the session's AWS config (ignores ~/.aws and AWS_* env)
aws_iso() {
  env -u AWS_PROFILE -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u AWS_SESSION_TOKEN \
      AWS_CONFIG_FILE="$SESSION_DIR/aws-config" \
      AWS_SHARED_CREDENTIALS_FILE="$SESSION_DIR/credentials" \
      AWS_DEFAULT_REGION="$REGION" "$@"
}

abort() { rm -rf "$SESSION_DIR"; err "$*"; exit 1; }

do_login() {
  if [ -d "$SESSION_DIR" ]; then
    err "Already logged in. Run: sh eks-login.sh logout"; exit 1
  fi
  for c in aws kubectl base64; do
    command -v "$c" >/dev/null 2>&1 || { err "$c is not installed"; exit 1; }
  done
  if [ -n "${KUBECONFIG:-}" ]; then
    note "Note: KUBECONFIG is set in your shell, so kubectl will not read ~/.kube/config."
    note "      Run 'unset KUBECONFIG' after login."
  fi

  echo "== Login to EKS cluster: $CLUSTER_NAME ($REGION) =="
  printf "AWS Access Key ID     : "; read -r ak
  printf "AWS Secret Access Key : "
  trap 'stty echo 2>/dev/null' INT TERM EXIT
  stty -echo 2>/dev/null; read -r sk; stty echo 2>/dev/null; echo
  trap - INT TERM EXIT
  [ -n "$ak" ] && [ -n "$sk" ] || { err "Access key and secret key are required"; exit 1; }

  umask 077
  mkdir -p "$SESSION_DIR"
  : > "$SESSION_DIR/aws-config"
  : > "$SESSION_DIR/credentials"

  # 1. Verify the user's own credentials
  user_arn=$(aws_iso AWS_ACCESS_KEY_ID="$ak" AWS_SECRET_ACCESS_KEY="$sk" \
    aws sts get-caller-identity --query Arn --output text 2>/dev/null)
  [ -n "$user_arn" ] || abort "Invalid AWS credentials"
  iam_user=${user_arn##*/}
  ok "Authenticated as IAM user : $iam_user"

  # 2. Assume the role (session name = IAM user, visible in CloudTrail)
  creds=$(aws_iso AWS_ACCESS_KEY_ID="$ak" AWS_SECRET_ACCESS_KEY="$sk" \
    aws sts assume-role --role-arn "$ROLE_ARN" \
      --role-session-name "$iam_user" --duration-seconds "$SESSION_DURATION" \
      --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken,Expiration]' \
      --output text 2>/dev/null)
  ak=""; sk=""   # long-term keys are no longer needed
  [ -n "$creds" ] || abort "Could not assume $ROLE_ARN (check sts:AssumeRole and the role's trust policy)"
  set -- $creds
  cat > "$SESSION_DIR/credentials" <<EOF
[$PROFILE]
aws_access_key_id = $1
aws_secret_access_key = $2
aws_session_token = $3
EOF
  expiry=$4
  ok "Assumed role            : ${ROLE_ARN##*/} (valid until $expiry)"

  # 3. Build a kubeconfig whose exec plugin uses the session credentials
  info=$(aws_iso AWS_PROFILE="$PROFILE" aws eks describe-cluster --name "$CLUSTER_NAME" \
    --query 'cluster.[endpoint,certificateAuthority.data]' --output text 2>/dev/null)
  [ -n "$info" ] || abort "describe-cluster failed (check eks:DescribeCluster on the role)"
  set -- $info
  endpoint=$1
  printf '%s' "$2" | base64 -d > "$SESSION_DIR/ca.crt" 2>/dev/null \
    || abort "could not decode the cluster CA certificate"

  K="$SESSION_DIR/kubeconfig"
  kubectl --kubeconfig "$K" config set-cluster "$CLUSTER_NAME" \
    --server="$endpoint" --certificate-authority="$SESSION_DIR/ca.crt" --embed-certs=true >/dev/null
  kubectl --kubeconfig "$K" config set-credentials "$CLUSTER_NAME-trainee" \
    --exec-api-version=client.authentication.k8s.io/v1beta1 \
    --exec-command=aws \
    --exec-arg=eks --exec-arg=get-token \
    --exec-arg=--cluster-name --exec-arg="$CLUSTER_NAME" \
    --exec-arg=--region --exec-arg="$REGION" \
    --exec-env=AWS_CONFIG_FILE="$SESSION_DIR/aws-config" \
    --exec-env=AWS_SHARED_CREDENTIALS_FILE="$SESSION_DIR/credentials" \
    --exec-env=AWS_PROFILE="$PROFILE" >/dev/null
  kubectl --kubeconfig "$K" config set-context "$CLUSTER_NAME" \
    --cluster="$CLUSTER_NAME" --user="$CLUSTER_NAME-trainee" \
    --namespace="$DEFAULT_NAMESPACE" >/dev/null
  kubectl --kubeconfig "$K" config use-context "$CLUSTER_NAME" >/dev/null

  # 4. Confirm the cluster accepts this identity (401 here = access entry problem)
  k8s_user=$(env -u KUBECONFIG -u AWS_ACCESS_KEY_ID -u AWS_SECRET_ACCESS_KEY -u AWS_SESSION_TOKEN \
    kubectl --kubeconfig "$K" auth whoami -o jsonpath='{.status.userInfo.username}' 2>&1) \
    || abort "Cluster rejected the login: $k8s_user (check the access entry)"

  # 5. Install it as ~/.kube/config, keeping a backup of the old one
  mkdir -p "$HOME/.kube"
  [ -f "$KUBE_CONFIG" ] && [ ! -f "$KUBE_BACKUP" ] && mv "$KUBE_CONFIG" "$KUBE_BACKUP"
  cp "$K" "$KUBE_CONFIG"
  chmod 600 "$KUBE_CONFIG"
  printf '%s|%s|%s\n' "$iam_user" "$k8s_user" "$expiry" > "$SESSION_DIR/info"

  ok "Kubernetes user         : $k8s_user"
  ok "Default namespace       : $DEFAULT_NAMESPACE"
  note "Logged in. Use kubectl normally. Run 'sh eks-login.sh logout' when done."
  note "Session expires at $expiry; after that, logout and login again."
}

do_logout() {
  if [ ! -d "$SESSION_DIR" ]; then
    echo "Not logged in."; exit 0
  fi
  rm -f "$KUBE_CONFIG"
  [ -f "$KUBE_BACKUP" ] && mv "$KUBE_BACKUP" "$KUBE_CONFIG"
  rm -rf "$SESSION_DIR"
  note "Logged out. Session credentials removed and ~/.kube/config restored."
}

do_status() {
  if [ ! -f "$SESSION_DIR/info" ]; then
    echo "Not logged in."; exit 0
  fi
  IFS='|' read -r iam_user k8s_user expiry < "$SESSION_DIR/info"
  echo "Logged in to $CLUSTER_NAME"
  echo "  IAM user        : $iam_user"
  echo "  Kubernetes user : $k8s_user"
  echo "  Expires         : $expiry"
}

case "${1:-}" in
  login)  do_login ;;
  logout) do_logout ;;
  status) do_status ;;
  *)      echo "Usage: sh $0 login | logout | status"; exit 1 ;;
esac