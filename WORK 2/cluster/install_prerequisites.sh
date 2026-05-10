#!/usr/bin/env bash
# =============================================================================
# install_prerequisites.sh — Install container runtime + kubeadm/kubelet/kubectl
# Run this on ALL machines (Master, Worker-1, Worker-2)
# =============================================================================
set -euo pipefail

K8S_VERSION="${K8S_VERSION:-1.30}"

echo "============================================="
echo " CNI Benchmark — Prerequisites Installation"
echo " Machine: $(hostname)"
echo "============================================="

# ----- 1. Update system -----
echo "[1/8] Updating system packages..."
sudo apt-get update -y
sudo apt-get upgrade -y

# ----- 2. Disable swap (required by kubelet) -----
echo "[2/8] Disabling swap..."
sudo swapoff -a
sudo sed -i '/ swap / s/^/#/' /etc/fstab || true

# ----- 3. Load required kernel modules -----
echo "[3/8] Loading kernel modules..."
cat <<EOF | sudo tee /etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF
sudo modprobe overlay
sudo modprobe br_netfilter

# ----- 4. Configure sysctl for Kubernetes networking -----
echo "[4/8] Applying sysctl network settings..."
cat <<EOF | sudo tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sudo sysctl --system

# ----- 5. Install containerd -----
echo "[5/8] Installing containerd..."
sudo apt-get install -y containerd apt-transport-https ca-certificates curl gnupg

# Configure containerd to use systemd cgroup driver
sudo mkdir -p /etc/containerd
containerd config default | sudo tee /etc/containerd/config.toml > /dev/null
sudo sed -i 's/SystemdCgroup \= false/SystemdCgroup \= true/g' /etc/containerd/config.toml
sudo systemctl restart containerd
sudo systemctl enable containerd

# ----- 6. Add Kubernetes apt repository -----
echo "[6/8] Adding Kubernetes apt repository (v${K8S_VERSION})..."
sudo mkdir -p /etc/apt/keyrings
curl -fsSL "https://pkgs.k8s.io/core:/stable:/v${K8S_VERSION}/deb/Release.key" | \
  sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg 2>/dev/null || true
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] \
  https://pkgs.k8s.io/core:/stable:/v${K8S_VERSION}/deb/ /" | \
  sudo tee /etc/apt/sources.list.d/kubernetes.list

# ----- 7. Install kubeadm, kubelet, kubectl -----
echo "[7/8] Installing kubeadm, kubelet, kubectl..."
sudo apt-get update -y
sudo apt-get install -y kubelet kubeadm kubectl
sudo apt-mark hold kubelet kubeadm kubectl

# ----- 8. Enable kubelet -----
echo "[8/8] Enabling kubelet service..."
sudo systemctl enable --now kubelet

echo ""
echo "============================================="
echo " Prerequisites installed successfully!"
echo " Machine: $(hostname)"
echo " containerd: $(containerd --version 2>/dev/null || echo 'installed')"
echo " kubeadm:    $(kubeadm version -o short 2>/dev/null || echo 'installed')"
echo " kubectl:    $(kubectl version --client -o yaml 2>/dev/null | grep gitVersion || echo 'installed')"
echo "============================================="
echo ""
echo "NEXT STEPS:"
echo "  MASTER:   bash cluster/setup_master.sh"
echo "  WORKERS:  bash cluster/setup_worker.sh"
