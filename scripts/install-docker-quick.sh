#!/bin/bash

# Script cài đặt nhanh Docker và Docker Compose (sử dụng script chính thức của Docker)
# Sử dụng: bash install-docker-quick.sh hoặc chmod +x install-docker-quick.sh && ./install-docker-quick.sh

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Kiểm tra quyền root
if [ "$EUID" -ne 0 ]; then 
    error "Vui lòng chạy script với quyền sudo"
    echo "Sử dụng: sudo bash install-docker-quick.sh"
    exit 1
fi

info "Tải và chạy script cài đặt Docker chính thức..."
curl -fsSL https://get.docker.com -o get-docker.sh
sh get-docker.sh

info "Cài đặt Docker Compose plugin..."
apt-get update -qq
apt-get install -y -qq docker-compose-plugin

info "Khởi động Docker service..."
systemctl start docker
systemctl enable docker

# Thêm user vào docker group
if [ -n "$SUDO_USER" ]; then
    info "Thêm user $SUDO_USER vào docker group..."
    usermod -aG docker $SUDO_USER
fi

# Xóa file tạm
rm -f get-docker.sh

echo ""
info "Cài đặt hoàn tất!"
echo ""
echo "Docker: $(docker --version)"
echo "Docker Compose: $(docker compose version)"
echo ""
if [ -n "$SUDO_USER" ]; then
    echo -e "${YELLOW}Lưu ý: Đăng xuất và đăng nhập lại để sử dụng docker không cần sudo${NC}"
fi
echo ""

