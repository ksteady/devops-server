#!/bin/bash

# Script test SSL configuration ở local
# Sử dụng: bash scripts/test-ssl-local.sh

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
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

header() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}"
}

# Kiểm tra services đang chạy
info "Kiểm tra Docker services..."
if ! docker compose ps | grep -q "Up"; then
    error "Docker services chưa chạy. Khởi động services trước:"
    echo "  docker compose up -d"
    exit 1
fi

# Kiểm tra SSL certificates
info "Kiểm tra SSL certificates..."
if [ ! -f "nginx/ssl/frontend.dev9x.info.crt" ] || [ ! -f "nginx/ssl/jenkins.dev9x.info.crt" ]; then
    warn "SSL certificates chưa được tạo. Tạo self-signed certificates..."
    bash scripts/generate-self-signed-ssl.sh
fi

# Kiểm tra /etc/hosts
info "Kiểm tra cấu hình /etc/hosts..."
if ! grep -q "frontend.dev9x.info" /etc/hosts 2>/dev/null; then
    warn "Chưa có entry trong /etc/hosts"
    echo ""
    echo "Thêm các dòng sau vào /etc/hosts:"
    echo "  127.0.0.1  frontend.dev9x.info"
    echo "  127.0.0.1  jenkins.dev9x.info"
    echo ""
    read -p "Bạn có muốn tự động thêm vào /etc/hosts? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        if [ "$EUID" -ne 0 ]; then
            error "Cần quyền sudo để thêm vào /etc/hosts"
            echo "Chạy lại với: sudo bash scripts/test-ssl-local.sh"
            exit 1
        fi
        echo "127.0.0.1  frontend.dev9x.info" >> /etc/hosts
        echo "127.0.0.1  jenkins.dev9x.info" >> /etc/hosts
        info "Đã thêm vào /etc/hosts"
    else
        warn "Vui lòng thêm thủ công vào /etc/hosts để test"
    fi
fi

# Test nginx configuration
header "1. Test Nginx Configuration"
info "Kiểm tra cấu hình nginx..."
if docker compose exec nginx nginx -t 2>&1 | grep -q "successful"; then
    info "Nginx configuration: OK"
else
    error "Nginx configuration có lỗi!"
    docker compose exec nginx nginx -t
    exit 1
fi

# Test HTTP redirect
header "2. Test HTTP to HTTPS Redirect"
info "Test redirect từ HTTP sang HTTPS..."

echo ""
info "Frontend HTTP redirect:"
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://frontend.dev9x.info 2>/dev/null || echo "000")
if [ "$HTTP_CODE" = "301" ] || [ "$HTTP_CODE" = "302" ]; then
    info "  HTTP redirect: OK (Code: $HTTP_CODE)"
else
    warn "  HTTP redirect: FAILED (Code: $HTTP_CODE)"
fi

echo ""
info "Jenkins HTTP redirect:"
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://jenkins.dev9x.info 2>/dev/null || echo "000")
if [ "$HTTP_CODE" = "301" ] || [ "$HTTP_CODE" = "302" ]; then
    info "  HTTP redirect: OK (Code: $HTTP_CODE)"
else
    warn "  HTTP redirect: FAILED (Code: $HTTP_CODE)"
fi

# Test SSL connection
header "3. Test SSL Connection"
info "Kiểm tra kết nối SSL..."

echo ""
info "Frontend SSL:"
if openssl s_client -connect frontend.dev9x.info:443 -servername frontend.dev9x.info </dev/null 2>/dev/null | grep -q "Verify return code: 0"; then
    info "  SSL connection: OK"
elif openssl s_client -connect frontend.dev9x.info:443 -servername frontend.dev9x.info </dev/null 2>/dev/null | grep -q "self-signed"; then
    warn "  SSL connection: OK (self-signed certificate - cảnh báo là bình thường)"
else
    error "  SSL connection: FAILED"
    openssl s_client -connect frontend.dev9x.info:443 -servername frontend.dev9x.info </dev/null 2>&1 | tail -5
fi

echo ""
info "Jenkins SSL:"
if openssl s_client -connect jenkins.dev9x.info:443 -servername jenkins.dev9x.info </dev/null 2>/dev/null | grep -q "Verify return code: 0"; then
    info "  SSL connection: OK"
elif openssl s_client -connect jenkins.dev9x.info:443 -servername jenkins.dev9x.info </dev/null 2>/dev/null | grep -q "self-signed"; then
    warn "  SSL connection: OK (self-signed certificate - cảnh báo là bình thường)"
else
    error "  SSL connection: FAILED"
    openssl s_client -connect jenkins.dev9x.info:443 -servername jenkins.dev9x.info </dev/null 2>&1 | tail -5
fi

# Test HTTPS access
header "4. Test HTTPS Access"
info "Kiểm tra truy cập HTTPS..."

echo ""
info "Frontend HTTPS:"
HTTPS_CODE=$(curl -k -s -o /dev/null -w "%{http_code}" https://frontend.dev9x.info 2>/dev/null || echo "000")
if [ "$HTTPS_CODE" = "200" ]; then
    info "  HTTPS access: OK (Code: $HTTPS_CODE)"
else
    warn "  HTTPS access: FAILED (Code: $HTTPS_CODE)"
fi

echo ""
info "Jenkins HTTPS:"
HTTPS_CODE=$(curl -k -s -o /dev/null -w "%{http_code}" https://jenkins.dev9x.info/jenkins 2>/dev/null || echo "000")
if [ "$HTTPS_CODE" = "200" ] || [ "$HTTPS_CODE" = "403" ] || [ "$HTTPS_CODE" = "302" ]; then
    info "  HTTPS access: OK (Code: $HTTPS_CODE)"
else
    warn "  HTTPS access: FAILED (Code: $HTTPS_CODE)"
fi

# Test Security Headers
header "5. Test Security Headers"
info "Kiểm tra security headers..."

echo ""
info "Frontend Security Headers:"
HEADERS=$(curl -k -s -I https://frontend.dev9x.info 2>/dev/null)
if echo "$HEADERS" | grep -q "Strict-Transport-Security"; then
    info "  HSTS: OK"
else
    warn "  HSTS: Missing"
fi

if echo "$HEADERS" | grep -q "X-Frame-Options"; then
    info "  X-Frame-Options: OK"
else
    warn "  X-Frame-Options: Missing"
fi

if echo "$HEADERS" | grep -q "X-Content-Type-Options"; then
    info "  X-Content-Type-Options: OK"
else
    warn "  X-Content-Type-Options: Missing"
fi

# Test certificate details
header "6. Certificate Details"
info "Thông tin certificates..."

echo ""
info "Frontend certificate:"
openssl x509 -in nginx/ssl/frontend.dev9x.info.crt -noout -subject -dates 2>/dev/null | sed 's/^/  /'

echo ""
info "Jenkins certificate:"
openssl x509 -in nginx/ssl/jenkins.dev9x.info.crt -noout -subject -dates 2>/dev/null | sed 's/^/  /'

# Summary
header "Test Summary"
echo ""
info "Để test trong trình duyệt:"
echo "  1. Truy cập: https://frontend.dev9x.info"
echo "  2. Truy cập: https://jenkins.dev9x.info/jenkins"
echo ""
warn "Lưu ý: Với self-signed certificates, trình duyệt sẽ hiển thị cảnh báo bảo mật."
info "  - Chrome/Edge: Click 'Advanced' -> 'Proceed to frontend.dev9x.info (unsafe)'"
info "  - Firefox: Click 'Advanced' -> 'Accept the Risk and Continue'"
echo ""
info "Test hoàn tất!"

