#!/bin/bash

POD_QUOTA=${POD_QUOTA:-5}
LB_QUOTA=${LB_QUOTA:-0}
INTERVAL=${INTERVAL:-10}

while true; do
  kubectl get students -o json | jq -c '.items[]' | while read -r student; do
    # 1. Read the desired state
    NAME=$(jq -r '.metadata.name' <<< "$student")
    STUDENT_UID=$(jq -r '.metadata.uid' <<< "$student")
    BATCH=$(jq -r '.spec.batch' <<< "$student")
    NS="student-$NAME"

    # 2. Create namespace, limit range, quota and RBAC
    kubectl apply -f - <<EOF || continue
apiVersion: v1
kind: Namespace
metadata:
  name: $NS
  labels:
    batch: "$BATCH"
  ownerReferences:            # delete student = delete namespace
    - apiVersion: joindevops.com/v1
      kind: Student
      name: $NAME
      uid: $STUDENT_UID
---
apiVersion: v1
kind: LimitRange
metadata:
  name: student-limits
  namespace: $NS
spec:
  limits:
    - type: Container
      defaultRequest:         # used if no request is given
        cpu: 100m
        memory: 128Mi
      default:                # used if no limit is given
        cpu: 200m
        memory: 256Mi
      min:
        cpu: 50m
        memory: 64Mi
      max:
        cpu: 500m
        memory: 512Mi
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: student-quota
  namespace: $NS
spec:
  hard:
    pods: "$POD_QUOTA"
    services.loadbalancers: "$LB_QUOTA"
    requests.cpu: "1"
    requests.memory: 1Gi
    limits.cpu: "2"
    limits.memory: 2Gi
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: student-admin
  namespace: $NS
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: admin
subjects:
  - apiGroup: rbac.authorization.k8s.io
    kind: User
    name: $NAME
EOF

    # 3. Report back in status
    kubectl patch student "$NAME" --subresource=status --type=merge \
      -p "{\"status\":{\"namespace\":\"$NS\"}}"
  done
  sleep "$INTERVAL"
done