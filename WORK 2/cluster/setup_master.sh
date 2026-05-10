#!/usr/bin/env bash
# =============================================================================
# setup_master.sh — Initialize Kubernetes control-plane on the MASTER node
# [MASTER] Run this ONLY on the Master machine.
#
# Usage:
#   API_SERVER_IP=<master-lan-ip> bash cluster/setup_master.sh
# =============================================================================
set -euo pipefail

POD_CIDR="${POD_CIDR:-10.244.0.0/16}"
API_SERVER_IP="${API_SERVER_IP:-}"
K8S_VERSION="${K8S_VERSION:-1.30.8}"

echo "============================================="
echo " [MASTER] Control-Plane Initialization"
echo "============================================="
echo " Pod CIDR           : ${POD_CIDR}"
echo " Kubernetes Version : v${K8S_VERSION}"
echo " API Server IP      : ${API_SERVER_IP:-auto-detect}"
echo ""

# ----- 1. Disable swap -----
echo "[1/6] Disabling swap..."
sudo swapoff -a
sudo sed -i '/ swap / s/^/#/' /etc/fstab || true

# ----- 2. Load kernel modules -----
echo "[2/6] Loading kernel modules..."
cat <<EOF | sudo tee /etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF
sudo modprobe overlay
sudo modprobe br_netfilter

# ----- 3. Sysctl settings -----
echo "[3/6] Applying sysctl settings..."
cat <<EOF | sudo tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sudo sysctl --system

# ----- 4. Build kubeadm init config -----
echo "[4/6] Generating kubeadm config..."
KUBEADM_CFG="/tmp/kubeadm-init.yaml"

ADVERTISE_LINE=""
if [[ -n "${API_SERVER_IP}" ]]; then
  ADVERTISE_LINE="advertiseAddress: ${API_SERVER_IP}"
fi

cat > "${KUBEADM_CFG}" <<KUBEADM_EOF
apiVersion: kubeadm.k8s.io/v1beta3
kind: ClusterConfiguration
kubernetesVersion: "v${K8S_VERSION}"
clusterName: "cni-bench-cluster"
networking:
  dnsDomain: "cluster.local"
  podSubnet: "${POD_CIDR}"
  serviceSubnet: "10.96.0.0/12"
apiServer:
  extraArgs:
    authorization-mode: Node,RBAC
---
apiVersion: kubeadm.k8s.io/v1beta3
kind: InitConfiguration
localAPIEndpoint:
  ${ADVERTISE_LINE}
  bindPort: 6443
nodeRegistration:
  criSocket: "unix:///run/containerd/containerd.sock"
  taints:
    - effect: NoSchedule
      key: node-role.kubernetes.io/control-plane
---
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
cgroupDriver: systemd
KUBEADM_EOF

# ----- 5. Initialize the cluster -----
echo "[5/6] Running kubeadm init (this may take 2-3 minutes)..."
sudo kubeadm init --config="${KUBEADM_CFG}" --upload-certs 2>&1 | tee /tmp/kubeadm-init.log

# ----- 6. Configure kubectl -----
echo "[6/6] Configuring kubectl for current user..."
mkdir -p "${HOME}/.kube"
sudo cp /etc/kubernetes/admin.conf "${HOME}/.kube/config"
sudo chown "$(id -u):$(id -g)" "${HOME}/.kube/config"
export KUBECONFIG="${HOME}/.kube/config"

echo ""
echo "============================================="
echo " [MASTER] Initialization Complete!"
echo "============================================="
echo ""
echo "Worker join command (copy this to Worker-1 and Worker-2):"
echo "-----------------------------------------------------------"
grep -A2 "kubeadm join" /tmp/kubeadm-init.log | tail -3
echo "-----------------------------------------------------------"
echo ""
echo "NEXT STEPS:"
echo "  1. Copy the join command above to each worker machine"
echo "  2. On Worker-1: bash cluster/setup_worker.sh"
echo "  3. On Worker-2: bash cluster/setup_worker.sh"
echo "  4. Back on Master: bash cluster/install_cni_flannel.sh (or calico/cilium)"
echo ""
echo "Label workers after they join:"
echo "  kubectl label node <worker-1-hostname> node-role=worker-1"
echo "  kubectl label node <worker-2-hostname> node-role=worker-2"
