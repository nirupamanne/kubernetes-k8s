# Needs bash, kubectl and jq. Replace <version> with your cluster version.
FROM alpine/k8s:1.37.4
COPY operator.sh /app/operator.sh
CMD ["bash", "/app/operator.sh"]
