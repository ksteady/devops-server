#!/bin/bash

# Script gỡ cài đặt Docker và Docker Compose trên Ubuntu
# Sử dụng: bash uninstall-docker.sh hoặc chmod +x uninstall-docker.sh && ./uninstall-docker.sh

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Kiểm tra quyền root
if [ "$EUID" -ne 0 ]; then 
    error "Vui lòng chạy script với quyền sudo"
    echo "Sử dụng: sudo bash uninstall-docker.sh"
    exit 1
fi

warn "Bạn sắp gỡ cài đặt Docker và Docker Compose"
read -p "Bạn có chắc chắn muốn tiếp tục? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    info "Đã hủy"
    exit 0
fi

info "Dừng Docker service..."
systemctl stop docker || true
systemctl stop docker.socket || true
systemctl stop containerd || true

info "Gỡ cài đặt Docker packages..."
apt-get purge -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin docker-ce-rootless-extras || true

info "Gỡ cài đặt Docker Compose standalone (nếu có)..."
rm -f /usr/local/bin/docker-compose
rm -f /usr/local/bin/docker compose

info "Xóa images, containers, volumes..."
rm -rf /var/lib/docker
rm -rf /var/lib/containerd

info "Xóa cấu hình Docker..."
rm -rf /etc/docker
rm -rf ~/.docker

info "Xóa Docker repository..."
rm -f /etc/apt/sources.list.d/docker.list
rm -f /etc/apt/keyrings/docker.gpg

info "Xóa Docker group (nếu không có user nào)..."
groupdel docker 2>/dev/null || true

info "Cập nhật package list..."
apt-get update -qq

info "Gỡ cài đặt hoàn tất!"

