#!/bin/bash

# Script thêm domain vào /etc/hosts
# Sử dụng: sudo bash scripts/add-domains-to-hosts.sh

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
    error "Script này cần quyền sudo"
    echo "Sử dụng: sudo bash scripts/add-domains-to-hosts.sh"
    exit 1
fi

HOSTS_FILE="/etc/hosts"
DOMAINS=(
    "127.0.0.1  frontend.dev9x.info"
    "127.0.0.1  jenkins.dev9x.info"
)

info "Thêm domain vào $HOSTS_FILE..."

# Kiểm tra và thêm từng domain
for domain_entry in "${DOMAINS[@]}"; do
    domain=$(echo "$domain_entry" | awk '{print $2}')
    
    if grep -q "$domain" "$HOSTS_FILE" 2>/dev/null; then
        warn "Domain $domain đã có trong $HOSTS_FILE"
    else
        echo "$domain_entry" >> "$HOSTS_FILE"
        info "Đã thêm: $domain_entry"
    fi
done

echo ""
info "Hoàn tất! Kiểm tra /etc/hosts:"
grep -E "(frontend.dev9x.info|jenkins.dev9x.info)" "$HOSTS_FILE" | sed 's/^/  /'

echo ""
info "Để xóa domain khỏi /etc/hosts, chạy:"
echo "  sudo sed -i '' '/dev9x.info/d' /etc/hosts"

