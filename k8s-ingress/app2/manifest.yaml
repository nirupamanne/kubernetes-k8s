apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-2
  labels:
    app: app-2
    purpose: ingress-demo
spec:
  replicas: 1
  selector:
    matchLabels:
      app: app-2
      purpose: ingress-demo
  template:
    metadata:
      labels:
        app: app-2
        purpose: ingress-demo
    spec:
      containers:
      - name: app-2
        image: joindevops/app2:1.0.0
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: app-2
spec:
  selector:
    app: app-2
    purpose: ingress-demo
  ports:
    - protocol: TCP
      port: 80 # service port
      targetPort: 80 # container port
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: app-2
  annotations:
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/listen-ports: '[{"HTTPS": 443}]'
    alb.ingress.kubernetes.io/certificate-arn: arn:aws:acm:us-east-1:160885265516:certificate/ba31fad4-58fe-4b63-a893-03a6ae9e8647
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/tags: Environment=dev,Project=roboshop
    alb.ingress.kubernetes.io/group.name: roboshop
spec:
  ingressClassName: alb
  rules:
  - host: "app2.daws92s.store" # Rule
    http: # Listener
      paths:
      - pathType: Prefix
        path: "/"
        backend:
          service:
            name: app-2 # app-1 service get the endpoints and add them to target group
            port:
              number: 80