#!/bin/bash

# Script tạo self-signed SSL certificates cho development/testing
# Sử dụng: bash scripts/generate-self-signed-ssl.sh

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

# Tạo thư mục nếu chưa có
mkdir -p nginx/ssl

info "Tạo self-signed SSL certificates..."

# Tạo certificate cho frontend.dev9x.info
info "Tạo certificate cho frontend.dev9x.info..."
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout nginx/ssl/frontend.dev9x.info.key \
  -out nginx/ssl/frontend.dev9x.info.crt \
  -subj "/C=VN/ST=HoChiMinh/L=HoChiMinh/O=Dev9x/OU=IT/CN=frontend.dev9x.info" \
  2>/dev/null

# Tạo certificate cho jenkins.dev9x.info
info "Tạo certificate cho jenkins.dev9x.info..."
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout nginx/ssl/jenkins.dev9x.info.key \
  -out nginx/ssl/jenkins.dev9x.info.crt \
  -subj "/C=VN/ST=HoChiMinh/L=HoChiMinh/O=Dev9x/OU=IT/CN=jenkins.dev9x.info" \
  2>/dev/null

# Tạo default certificate
info "Tạo default certificate..."
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout nginx/ssl/default.key \
  -out nginx/ssl/default.crt \
  -subj "/C=VN/ST=HoChiMinh/L=HoChiMinh/O=Dev9x/OU=IT/CN=default" \
  2>/dev/null

# Set permissions
info "Thiết lập permissions..."
chmod 644 nginx/ssl/*.crt 2>/dev/null || true
chmod 600 nginx/ssl/*.key 2>/dev/null || true

info "Hoàn tất! Certificates đã được tạo trong thư mục nginx/ssl/"
echo ""
warn "Lưu ý: Đây là self-signed certificates, chỉ dùng cho development/testing"
warn "Trình duyệt sẽ hiển thị cảnh báo bảo mật khi truy cập"
echo ""
info "Để reload nginx với certificates mới:"
echo "  docker compose exec nginx nginx -s reload"

