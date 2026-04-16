#!/bin/bash
set -e

echo "===== Updating system ====="
sudo apt-get update -y
sudo apt-get install -y curl apt-transport-https ca-certificates gnupg lsb-release

echo "===== Install Docker ====="
sudo apt-get install -y docker.io
sudo systemctl enable docker
sudo systemctl start docker
sudo usermod -aG docker $USER

echo "===== Install kubectl ====="
curl -LO "https://dl.k8s.io/release/$(curl -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"

chmod +x kubectl
sudo mv kubectl /usr/local/bin/

echo "===== Install Kind ====="
curl -Lo ./kind https://kind.sigs.k8s.io/dl/latest/kind-linux-amd64
chmod +x kind
sudo mv kind /usr/local/bin/

echo "===== Install Helm ====="
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

echo "===== Create Kind Cluster Config ====="
cat <<EOF > kind-demo.yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
networking:
  disableDefaultCNI: true       # We'll use Calico
  podSubnet: "192.168.0.0/16"  # Pod IP range
nodes:
- role: control-plane
  extraPortMappings:
  # Litmus / ChaosCenter NodePort
  - containerPort: 32000
    hostPort: 32000
    listenAddress: "0.0.0.0"
  # Optional extra ports for other services
  - containerPort: 30000
    hostPort: 30000
    listenAddress: "0.0.0.0"
  - containerPort: 31000
    hostPort: 31000
    listenAddress: "0.0.0.0"
  - containerPort: 30080
    hostPort: 80
    listenAddress: "0.0.0.0"
  - containerPort: 30443
    hostPort: 443
    listenAddress: "0.0.0.0"
  - containerPort: 32001
    hostPort: 32001
    listenAddress: "0.0.0.0"
  - containerPort: 32002
    hostPort: 8080
    listenAddress: "0.0.0.0"
  - containerPort: 32003
    hostPort: 32003
    listenAddress: "0.0.0.0"
- role: worker
- role: worker
EOF

echo "===== Create Kind Cluster ====="
kind create cluster --name demolab --config kind-demo.yaml

echo "===== Install Calico CNI ====="
kubectl apply -f https://projectcalico.docs.tigera.io/manifests/calico.yaml

echo "===== Wait for nodes ====="
kubectl wait --for=condition=Ready nodes --all --timeout=120s

echo "===== Install LitmusChaos ====="
helm repo add litmuschaos https://litmuschaos.github.io/litmus-helm
helm repo update

helm install litmus litmuschaos/litmus \
  -n litmus --create-namespace

echo "===== Waiting for Litmus pods ====="
kubectl wait --for=condition=Ready pod --all -n litmus --timeout=300s

echo "===== DONE ====="
echo "Access Litmus UI at:"
echo "http://<EC2_PUBLIC_IP>:32000"
echo "Login: admin / litmus"