# Production Deployment Guide

Hướng dẫn chi tiết để deploy hệ thống lên môi trường production một cách an toàn và đáng tin cậy.

## Trước khi bắt đầu

1. **Đọc kỹ các tài liệu:**
   - `PRODUCTION-CHECKLIST.md` - Checklist đầy đủ
   - `SECURITY-NOTES.md` - Security considerations
   - `DEPLOYMENT.md` - Hướng dẫn deploy chi tiết

2. **Chuẩn bị:**
   - Server với Ubuntu 20.04+ hoặc Debian 11+
   - Domain names đã được cấu hình DNS
   - Quyền root/sudo trên server
   - SSH key-based authentication đã được thiết lập

## Quy trình Deploy Production

### Phase 1: Chuẩn bị Server

#### 1.1. Cập nhật hệ thống

```bash
sudo apt-get update
sudo apt-get upgrade -y
sudo apt-get install -y curl wget git
```

#### 1.2. Cài đặt Docker và Docker Compose

```bash
# Sử dụng script tự động
bash scripts/install-docker.sh

# Hoặc script nhanh
bash scripts/install-docker-quick.sh

# Kiểm tra cài đặt
docker --version
docker compose version
```

#### 1.3. Cấu hình Firewall

```bash
# Cho phép SSH
sudo ufw allow 22/tcp

# Cho phép HTTP và HTTPS
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp

# Kích hoạt firewall
sudo ufw enable
sudo ufw status verbose
```

#### 1.4. Cấu hình SSH Security

```bash
# Chỉnh sửa SSH config
sudo nano /etc/ssh/sshd_config

# Đảm bảo các settings sau:
# PasswordAuthentication no
# PermitRootLogin no
# PubkeyAuthentication yes

# Restart SSH
sudo systemctl restart sshd
```

### Phase 2: Cấu hình DNS

#### 2.1. Thêm DNS Records

Thêm các A records trỏ về IP server của bạn:

```
frontend.dev9x.info  A  <your-server-ip>  TTL 3600
jenkins.dev9x.info   A  <your-server-ip>  TTL 3600
```

#### 2.2. Kiểm tra DNS Propagation

```bash
# Kiểm tra DNS đã propagate chưa
dig frontend.dev9x.info +short
dig jenkins.dev9x.info +short

# Hoặc với nslookup
nslookup frontend.dev9x.info
nslookup jenkins.dev9x.info
```

**Lưu ý:** DNS có thể mất vài phút đến vài giờ để propagate. Đợi DNS hoàn tất trước khi tiếp tục.

### Phase 3: Cấu hình SSL Certificates

#### 3.1. Cài đặt Certbot

```bash
# Cài đặt certbot
sudo apt-get install certbot

# Hoặc sử dụng snap (khuyến nghị)
sudo snap install --classic certbot
sudo ln -sf /snap/bin/certbot /usr/bin/certbot
```

#### 3.2. Lấy Let's Encrypt Certificates

```bash
# Dừng nginx tạm thời
docker compose stop nginx

# Lấy certificates
sudo certbot certonly --standalone \
  -d frontend.dev9x.info \
  -d jenkins.dev9x.info \
  --email admin@dev9x.info \
  --agree-tos \
  --non-interactive

# Copy certificates vào thư mục nginx/ssl/
mkdir -p nginx/ssl
sudo cp /etc/letsencrypt/live/frontend.dev9x.info/fullchain.pem nginx/ssl/frontend.dev9x.info.crt
sudo cp /etc/letsencrypt/live/frontend.dev9x.info/privkey.pem nginx/ssl/frontend.dev9x.info.key
sudo cp /etc/letsencrypt/live/jenkins.dev9x.info/fullchain.pem nginx/ssl/jenkins.dev9x.info.crt
sudo cp /etc/letsencrypt/live/jenkins.dev9x.info/privkey.pem nginx/ssl/jenkins.dev9x.info.key

# Copy default certificate
sudo cp nginx/ssl/frontend.dev9x.info.crt nginx/ssl/default.crt
sudo cp nginx/ssl/frontend.dev9x.info.key nginx/ssl/default.key

# Set permissions
sudo chmod 644 nginx/ssl/*.crt
sudo chmod 600 nginx/ssl/*.key
sudo chown $USER:$USER nginx/ssl/*
```

#### 3.3. Thiết lập Auto-renewal

```bash
# Kiểm tra certbot timer
sudo systemctl status certbot.timer

# Kích hoạt nếu chưa chạy
sudo systemctl enable certbot.timer
sudo systemctl start certbot.timer

# Hoặc sử dụng cron
sudo crontab -e
# Thêm dòng:
# 0 2,14 * * * certbot renew --quiet --deploy-hook "cd /path/to/devops-server && docker compose exec -T nginx nginx -s reload"
```

### Phase 4: Deploy Application

#### 4.1. Clone Repository

```bash
# Clone repository
git clone <repository-url> devops-server
cd devops-server
```

#### 4.2. Khởi động Services

```bash
# Khởi động tất cả services
docker compose up -d

# Kiểm tra trạng thái
docker compose ps

# Xem logs
docker compose logs -f
```

#### 4.3. Kiểm tra Services

```bash
# Kiểm tra health checks
docker compose ps

# Kiểm tra logs
docker compose logs nginx
docker compose logs jenkins
docker compose logs frontend
```

### Phase 5: Verification

#### 5.1. Chạy Production Readiness Check

```bash
bash scripts/check-production-ready.sh
```

#### 5.2. Test Manual

```bash
# Test nginx configuration
docker compose exec nginx nginx -t

# Test SSL
openssl s_client -connect frontend.dev9x.info:443 -servername frontend.dev9x.info
openssl s_client -connect jenkins.dev9x.info:443 -servername jenkins.dev9x.info

# Test HTTP redirect
curl -I http://frontend.dev9x.info
curl -I http://jenkins.dev9x.info

# Test HTTPS
curl -I https://frontend.dev9x.info
curl -I https://jenkins.dev9x.info/jenkins

# Test security headers
curl -I https://frontend.dev9x.info | grep -i "strict-transport-security"
```

#### 5.3. Test trong trình duyệt

1. Truy cập: `https://frontend.dev9x.info`
2. Truy cập: `https://jenkins.dev9x.info/jenkins`
3. Kiểm tra SSL certificate (phải là Let's Encrypt, không có cảnh báo)
4. Kiểm tra security headers bằng browser DevTools

### Phase 6: Post-Deployment

#### 6.1. Thiết lập Monitoring

- Thiết lập uptime monitoring (UptimeRobot, Pingdom, etc.)
- Thiết lập log aggregation (nếu có)
- Thiết lập alerting cho:
  - Container down
  - High resource usage
  - SSL certificate expiration
  - Disk space low

#### 6.2. Thiết lập Backup

```bash
# Tạo script backup tự động
# Xem DEPLOYMENT.md phần "Backup Jenkins data"

# Test backup và restore
bash scripts/backup-jenkins.sh
# Test restore process
```

#### 6.3. Document

- Ghi lại IP server, domain, credentials (lưu an toàn)
- Document các thay đổi đã thực hiện
- Cập nhật contact information trong PRODUCTION-CHECKLIST.md

## Rollback Procedure

Nếu có vấn đề sau khi deploy:

```bash
# Dừng services
docker compose down

# Restore từ backup (nếu cần)
# Xem DEPLOYMENT.md phần "Backup Jenkins data"

# Khởi động lại với cấu hình cũ
docker compose up -d
```

## Maintenance Schedule

### Hàng ngày
- Kiểm tra logs cho errors
- Kiểm tra resource usage
- Kiểm tra backup đã chạy thành công

### Hàng tuần
- Review logs cho anomalies
- Kiểm tra backup success rates
- Review resource usage trends
- Update documentation nếu cần

### Hàng tháng
- Review và apply security patches
- Review dependency updates
- Test disaster recovery procedure
- Review và update SSL certificates status

## Troubleshooting

Xem `DEPLOYMENT.md` phần "Troubleshooting" để biết cách xử lý các vấn đề thường gặp.

## Support

- Xem `PRODUCTION-CHECKLIST.md` phần "Support Information"
- Đảm bảo contact information đã được cập nhật
- Document escalation procedures

## Tài liệu tham khảo

- `PRODUCTION-CHECKLIST.md` - Checklist đầy đủ
- `SECURITY-NOTES.md` - Security best practices
- `DEPLOYMENT.md` - Hướng dẫn deploy chi tiết
- `README.md` - Tổng quan và hướng dẫn sử dụng

