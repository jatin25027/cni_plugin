#!/bin/bash
###############################################################################
# [WORKER-1] Kubernetes Worker Node Setup Script
# Machine: Worker-1 (Service A - Frontend will run here)
# IP: 192.168.192.170
# OS: Ubuntu 22.04
###############################################################################

set -euo pipefail

echo "============================================="
echo "  WORKER-1: Kubernetes Node Setup"
echo "  Hostname: $(hostname)"
echo "  IP: $(hostname -I | awk '{print $1}')"
echo "============================================="

#------------------------------------------------------------------------------
# STEP 1: System Prerequisites
#------------------------------------------------------------------------------
echo ""
echo "[STEP 1] Disabling swap..."
sudo swapoff -a
sudo sed -i '/ swap / s/^\(.*\)$/#\1/g' /etc/fstab
echo "  ✓ Swap disabled"

echo ""
echo "[STEP 2] Loading kernel modules..."
cat <<EOF | sudo tee /etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF

sudo modprobe overlay
sudo modprobe br_netfilter
echo "  ✓ Kernel modules loaded"

echo ""
echo "[STEP 3] Setting sysctl parameters..."
cat <<EOF | sudo tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF

sudo sysctl --system
echo "  ✓ Sysctl parameters applied"

#------------------------------------------------------------------------------
# STEP 2: Install containerd (Container Runtime)
#------------------------------------------------------------------------------
echo ""
echo "[STEP 4] Installing containerd..."

# Install dependencies
sudo apt-get update -y
sudo apt-get install -y \
    apt-transport-https \
    ca-certificates \
    curl \
    gnupg \
    lsb-release \
    software-properties-common

# Add Docker's official GPG key and repo (for containerd)
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg --yes
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt-get update -y
sudo apt-get install -y containerd.io

# Configure containerd to use systemd cgroup driver
sudo mkdir -p /etc/containerd
containerd config default | sudo tee /etc/containerd/config.toml > /dev/null
sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/g' /etc/containerd/config.toml

sudo systemctl restart containerd
sudo systemctl enable containerd
echo "  ✓ containerd installed and configured"

#------------------------------------------------------------------------------
# STEP 3: Install Docker CLI (for building images)
#------------------------------------------------------------------------------
echo ""
echo "[STEP 5] Installing Docker..."
sudo apt-get install -y docker-ce docker-ce-cli docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker $USER
sudo systemctl enable docker
sudo systemctl start docker
echo "  ✓ Docker installed"

#------------------------------------------------------------------------------
# STEP 4: Install kubeadm, kubelet, kubectl
#------------------------------------------------------------------------------
echo ""
echo "[STEP 6] Installing kubeadm, kubelet, kubectl..."

# Add Kubernetes apt repository (v1.29)
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.29/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg --yes

echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.29/deb/ /' | \
    sudo tee /etc/apt/sources.list.d/kubernetes.list

sudo apt-get update -y
sudo apt-get install -y kubelet kubeadm kubectl
sudo apt-mark hold kubelet kubeadm kubectl

sudo systemctl enable kubelet
echo "  ✓ kubeadm, kubelet, kubectl installed"

#------------------------------------------------------------------------------
# STEP 5: Install additional tools needed for benchmarking
#------------------------------------------------------------------------------
echo ""
echo "[STEP 7] Installing benchmarking tools..."
sudo apt-get install -y jq bc python3 python3-pip
pip3 install requests flask 2>/dev/null || true

# Install 'hey' HTTP load generator
if ! command -v hey &> /dev/null; then
    echo "  Installing 'hey' load testing tool..."
    wget -q https://hey-release.s3.us-east-2.amazonaws.com/hey_linux_amd64 -O /tmp/hey
    chmod +x /tmp/hey
    sudo mv /tmp/hey /usr/local/bin/hey
fi
echo "  ✓ Benchmarking tools installed"

#------------------------------------------------------------------------------
# STEP 6: Label this node
#------------------------------------------------------------------------------
echo ""
echo "[STEP 8] Summary"
echo "============================================="
echo "  Worker-1 setup complete!"
echo "  "
echo "  NEXT STEPS:"
echo "  1. Run the setup script on MASTER node"
echo "  2. On MASTER: sudo kubeadm init --pod-network-cidr=10.244.0.0/16"
echo "  3. MASTER will output a 'kubeadm join' command"
echo "  4. Run that join command HERE on Worker-1 with sudo"
echo "  5. After joining, on MASTER run:"
echo "     kubectl label node <worker1-hostname> node-role=worker-1"
echo "     kubectl label node <worker1-hostname> service-placement=service-a"
echo "============================================="
