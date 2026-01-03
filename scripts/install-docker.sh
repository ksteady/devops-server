#!/bin/bash

# Script cài đặt Docker và Docker Compose trên Ubuntu
# Sử dụng: bash install-docker.sh hoặc chmod +x install-docker.sh && ./install-docker.sh

set -e  # Dừng script nếu có lỗi

# Màu sắc cho output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Hàm in thông báo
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
check_root() {
    if [ "$EUID" -ne 0 ]; then 
        error "Vui lòng chạy script với quyền sudo"
        echo "Sử dụng: sudo bash install-docker.sh"
        exit 1
    fi
}

# Kiểm tra hệ điều hành
check_os() {
    if [ ! -f /etc/os-release ]; then
        error "Không thể xác định hệ điều hành"
        exit 1
    fi
    
    . /etc/os-release
    
    if [ "$ID" != "ubuntu" ] && [ "$ID" != "debian" ]; then
        warn "Script này được thiết kế cho Ubuntu/Debian. Bạn đang sử dụng: $ID"
        read -p "Bạn có muốn tiếp tục? (y/n) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi
    
    info "Hệ điều hành: $PRETTY_NAME"
}

# Kiểm tra Docker đã được cài đặt chưa
check_existing_docker() {
    if command -v docker &> /dev/null; then
        warn "Docker đã được cài đặt: $(docker --version)"
        read -p "Bạn có muốn cài đặt lại? (y/n) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 0
        fi
    fi
}

# Cài đặt dependencies
install_dependencies() {
    info "Cập nhật package list..."
    apt-get update -qq
    
    info "Cài đặt các dependencies cần thiết..."
    apt-get install -y -qq \
        ca-certificates \
        curl \
        gnupg \
        lsb-release \
        apt-transport-https \
        software-properties-common
}

# Thêm Docker repository
add_docker_repo() {
    info "Thêm Docker GPG key..."
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    chmod a+r /etc/apt/keyrings/docker.gpg
    
    info "Thêm Docker repository..."
    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
      $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null
    
    apt-get update -qq
}

# Cài đặt Docker Engine
install_docker() {
    info "Cài đặt Docker Engine..."
    apt-get install -y -qq \
        docker-ce \
        docker-ce-cli \
        containerd.io \
        docker-buildx-plugin \
        docker-compose-plugin
    
    info "Khởi động Docker service..."
    systemctl start docker
    systemctl enable docker
    
    info "Docker đã được cài đặt thành công: $(docker --version)"
}

# Cài đặt Docker Compose standalone (nếu cần)
install_docker_compose_standalone() {
    info "Kiểm tra Docker Compose..."
    
    # Kiểm tra Docker Compose plugin (khuyến nghị)
    if docker compose version &> /dev/null; then
        info "Docker Compose plugin đã có sẵn: $(docker compose version)"
        return
    fi
    
    # Cài đặt Docker Compose standalone nếu plugin không có
    warn "Docker Compose plugin không tìm thấy, cài đặt standalone version..."
    
    DOCKER_COMPOSE_VERSION=$(curl -s https://api.github.com/repos/docker/compose/releases/latest | grep 'tag_name' | cut -d\" -f4)
    DOCKER_COMPOSE_VERSION=${DOCKER_COMPOSE_VERSION:-v2.24.0}  # Fallback version
    
    info "Tải Docker Compose $DOCKER_COMPOSE_VERSION..."
    curl -L "https://github.com/docker/compose/releases/download/${DOCKER_COMPOSE_VERSION}/docker-compose-$(uname -s)-$(uname -m)" \
        -o /usr/local/bin/docker-compose
    
    chmod +x /usr/local/bin/docker-compose
    
    # Tạo symlink cho docker compose (không có dấu gạch ngang)
    ln -sf /usr/local/bin/docker-compose /usr/local/bin/docker compose
    
    info "Docker Compose đã được cài đặt: $(docker-compose --version)"
}

# Thêm user vào docker group (optional)
add_user_to_docker_group() {
    if [ -n "$SUDO_USER" ]; then
        info "Thêm user $SUDO_USER vào docker group..."
        usermod -aG docker $SUDO_USER
        warn "User $SUDO_USER đã được thêm vào docker group"
        warn "Bạn cần đăng xuất và đăng nhập lại để sử dụng docker không cần sudo"
    fi
}

# Kiểm tra cài đặt
verify_installation() {
    info "Kiểm tra cài đặt..."
    
    echo ""
    echo "=========================================="
    echo "  KẾT QUẢ CÀI ĐẶT"
    echo "=========================================="
    
    if command -v docker &> /dev/null; then
        echo -e "${GREEN}✓${NC} Docker: $(docker --version)"
    else
        echo -e "${RED}✗${NC} Docker: Không tìm thấy"
    fi
    
    if docker compose version &> /dev/null; then
        echo -e "${GREEN}✓${NC} Docker Compose (plugin): $(docker compose version)"
    elif command -v docker-compose &> /dev/null; then
        echo -e "${GREEN}✓${NC} Docker Compose (standalone): $(docker-compose --version)"
    else
        echo -e "${RED}✗${NC} Docker Compose: Không tìm thấy"
    fi
    
    if systemctl is-active --quiet docker; then
        echo -e "${GREEN}✓${NC} Docker service: Đang chạy"
    else
        echo -e "${RED}✗${NC} Docker service: Không chạy"
    fi
    
    echo "=========================================="
    echo ""
    
    info "Chạy test: docker run hello-world"
    if docker run --rm hello-world &> /dev/null; then
        info "Test thành công! Docker hoạt động bình thường."
    else
        warn "Không thể chạy test container. Kiểm tra lại cài đặt."
    fi
}

# Main function
main() {
    echo ""
    echo "=========================================="
    echo "  CÀI ĐẶT DOCKER VÀ DOCKER COMPOSE"
    echo "=========================================="
    echo ""
    
    check_root
    check_os
    check_existing_docker
    install_dependencies
    add_docker_repo
    install_docker
    install_docker_compose_standalone
    add_user_to_docker_group
    verify_installation
    
    echo ""
    info "Cài đặt hoàn tất!"
    if [ -n "$SUDO_USER" ]; then
        warn "Lưu ý: Đăng xuất và đăng nhập lại để sử dụng docker không cần sudo"
    fi
    echo ""
}

# Chạy main function
main

