#!/bin/bash

# Script kiểm tra hệ thống đã sẵn sàng cho production chưa
# Sử dụng: bash scripts/check-production-ready.sh

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

PASSED=0
FAILED=0
WARNINGS=0

info() {
    echo -e "${GREEN}[PASS]${NC} $1"
    ((PASSED++))
}

warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
    ((WARNINGS++))
}

error() {
    echo -e "${RED}[FAIL]${NC} $1"
    ((FAILED++))
}

header() {
    echo ""
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}"
}

# Kiểm tra Docker và Docker Compose
header "1. Kiểm tra Docker Environment"

if command -v docker &> /dev/null; then
    DOCKER_VERSION=$(docker --version)
    info "Docker đã được cài đặt: $DOCKER_VERSION"
else
    error "Docker chưa được cài đặt"
fi

if docker compose version &> /dev/null; then
    COMPOSE_VERSION=$(docker compose version)
    info "Docker Compose đã được cài đặt: $COMPOSE_VERSION"
else
    error "Docker Compose chưa được cài đặt"
fi

# Kiểm tra SSL Certificates
header "2. Kiểm tra SSL Certificates"

if [ -f "nginx/ssl/frontend.dev9x.info.crt" ] && [ -f "nginx/ssl/frontend.dev9x.info.key" ]; then
    CERT_SUBJECT=$(openssl x509 -in nginx/ssl/frontend.dev9x.info.crt -noout -subject 2>/dev/null | sed 's/subject=//')
    CERT_EXPIRY=$(openssl x509 -in nginx/ssl/frontend.dev9x.info.crt -noout -enddate 2>/dev/null | sed 's/notAfter=//')
    
    if echo "$CERT_SUBJECT" | grep -q "CN=frontend.dev9x.info"; then
        if echo "$CERT_SUBJECT" | grep -q "O=Dev9x"; then
            warn "Frontend certificate là self-signed (KHÔNG phù hợp cho production)"
        else
            info "Frontend certificate từ CA uy tín"
        fi
        info "Frontend certificate expires: $CERT_EXPIRY"
    fi
else
    error "Frontend SSL certificate không tìm thấy"
fi

if [ -f "nginx/ssl/jenkins.dev9x.info.crt" ] && [ -f "nginx/ssl/jenkins.dev9x.info.key" ]; then
    CERT_SUBJECT=$(openssl x509 -in nginx/ssl/jenkins.dev9x.info.crt -noout -subject 2>/dev/null | sed 's/subject=//')
    CERT_EXPIRY=$(openssl x509 -in nginx/ssl/jenkins.dev9x.info.crt -noout -enddate 2>/dev/null | sed 's/notAfter=//')
    
    if echo "$CERT_SUBJECT" | grep -q "CN=jenkins.dev9x.info"; then
        if echo "$CERT_SUBJECT" | grep -q "O=Dev9x"; then
            warn "Jenkins certificate là self-signed (KHÔNG phù hợp cho production)"
        else
            info "Jenkins certificate từ CA uy tín"
        fi
        info "Jenkins certificate expires: $CERT_EXPIRY"
    fi
else
    error "Jenkins SSL certificate không tìm thấy"
fi

# Kiểm tra file permissions
if [ -f "nginx/ssl/frontend.dev9x.info.key" ]; then
    PERMS=$(stat -f "%A" nginx/ssl/frontend.dev9x.info.key 2>/dev/null || stat -c "%a" nginx/ssl/frontend.dev9x.info.key 2>/dev/null)
    if [ "$PERMS" = "600" ] || [ "$PERMS" = "400" ]; then
        info "SSL private key permissions: $PERMS (OK)"
    else
        warn "SSL private key permissions: $PERMS (nên là 600)"
    fi
fi

# Kiểm tra Nginx Configuration
header "3. Kiểm tra Nginx Configuration"

if docker compose ps nginx 2>/dev/null | grep -q "Up"; then
    if docker compose exec nginx nginx -t 2>&1 | grep -q "successful"; then
        info "Nginx configuration hợp lệ"
    else
        error "Nginx configuration có lỗi"
    fi
else
    warn "Nginx container chưa chạy"
fi

# Kiểm tra Security Headers
if docker compose ps nginx 2>/dev/null | grep -q "Up"; then
    HEADERS=$(curl -k -s -I https://localhost 2>/dev/null || echo "")
    if echo "$HEADERS" | grep -q "Strict-Transport-Security"; then
        info "HSTS header được cấu hình"
    else
        warn "HSTS header chưa được kiểm tra (cần domain trong /etc/hosts)"
    fi
fi

# Kiểm tra Docker Compose Configuration
header "4. Kiểm tra Docker Compose Configuration"

if [ -f "docker-compose.yml" ]; then
    # Kiểm tra resource limits
    if grep -q "deploy:" docker-compose.yml && grep -q "resources:" docker-compose.yml; then
        info "Resource limits đã được cấu hình"
    else
        warn "Resource limits chưa được cấu hình đầy đủ"
    fi
    
    # Kiểm tra security options
    if grep -q "no-new-privileges" docker-compose.yml; then
        info "Security option 'no-new-privileges' đã được bật"
    else
        warn "Security option 'no-new-privileges' chưa được bật"
    fi
    
    # Kiểm tra logging
    if grep -q "logging:" docker-compose.yml; then
        info "Logging configuration đã được thiết lập"
    else
        warn "Logging configuration chưa được thiết lập"
    fi
    
    # Kiểm tra health checks
    if grep -q "healthcheck:" docker-compose.yml; then
        info "Health checks đã được cấu hình"
    else
        warn "Health checks chưa được cấu hình"
    fi
else
    error "docker-compose.yml không tìm thấy"
fi

# Kiểm tra Firewall
header "5. Kiểm tra Network Security"

if command -v ufw &> /dev/null; then
    UFW_STATUS=$(sudo ufw status 2>/dev/null || echo "inactive")
    if echo "$UFW_STATUS" | grep -q "Status: active"; then
        info "UFW firewall đang hoạt động"
        if echo "$UFW_STATUS" | grep -q "80/tcp" && echo "$UFW_STATUS" | grep -q "443/tcp"; then
            info "Ports 80 và 443 đã được mở"
        else
            warn "Ports 80 và 443 có thể chưa được mở trong firewall"
        fi
    else
        warn "UFW firewall chưa được kích hoạt"
    fi
else
    warn "UFW không được cài đặt (kiểm tra iptables thủ công)"
fi

# Kiểm tra Services Status
header "6. Kiểm tra Services Status"

if docker compose ps 2>/dev/null | grep -q "Up"; then
    SERVICES=$(docker compose ps --format "{{.Name}}:{{.Status}}" 2>/dev/null)
    while IFS= read -r service; do
        NAME=$(echo "$service" | cut -d: -f1)
        STATUS=$(echo "$service" | cut -d: -f2-)
        if echo "$STATUS" | grep -q "Up"; then
            if echo "$STATUS" | grep -q "healthy"; then
                info "$NAME: $STATUS"
            elif echo "$STATUS" | grep -q "unhealthy"; then
                error "$NAME: $STATUS"
            else
                info "$NAME: $STATUS"
            fi
        else
            error "$NAME: $STATUS"
        fi
    done <<< "$SERVICES"
else
    warn "Docker services chưa được khởi động"
fi

# Kiểm tra Backup Configuration
header "7. Kiểm tra Backup Configuration"

if [ -d "jenkins/data" ]; then
    DATA_SIZE=$(du -sh jenkins/data 2>/dev/null | awk '{print $1}')
    info "Jenkins data directory tồn tại (Size: $DATA_SIZE)"
    warn "Đảm bảo backup schedule đã được thiết lập"
else
    warn "Jenkins data directory chưa tồn tại"
fi

# Summary
header "Tổng kết"

TOTAL=$((PASSED + FAILED + WARNINGS))
echo ""
echo "Tổng số kiểm tra: $TOTAL"
echo -e "${GREEN}Passed: $PASSED${NC}"
echo -e "${YELLOW}Warnings: $WARNINGS${NC}"
echo -e "${RED}Failed: $FAILED${NC}"
echo ""

if [ $FAILED -eq 0 ] && [ $WARNINGS -eq 0 ]; then
    echo -e "${GREEN}Hệ thống đã sẵn sàng cho production!${NC}"
    exit 0
elif [ $FAILED -eq 0 ]; then
    echo -e "${YELLOW}Hệ thống gần như sẵn sàng, nhưng có một số cảnh báo cần xem xét.${NC}"
    echo "Xem PRODUCTION-CHECKLIST.md để biết thêm chi tiết."
    exit 0
else
    echo -e "${RED}Hệ thống chưa sẵn sàng cho production. Vui lòng khắc phục các lỗi trên.${NC}"
    echo "Xem PRODUCTION-CHECKLIST.md và SECURITY-NOTES.md để biết thêm chi tiết."
    exit 1
fi

