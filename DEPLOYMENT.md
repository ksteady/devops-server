# Hướng dẫn Deploy và Cấu hình

## Tổng quan

Hệ thống sử dụng nginx reverse proxy để điều hướng tất cả traffic đến các ứng dụng:
- **Frontend**: `https://frontend.dev9x.info`
- **Jenkins**: `https://jenkins.dev9x.info/jenkins`

Tất cả truy cập đều được mã hóa bằng SSL/TLS và HTTP tự động redirect sang HTTPS.

## Các bước Deploy

### 1. Chuẩn bị Server

```bash
# Cài đặt Docker và Docker Compose
bash scripts/install-docker.sh

# Hoặc script nhanh
bash scripts/install-docker-quick.sh
```

### 2. Cấu hình DNS

Thêm DNS records trỏ về IP server:

```
frontend.dev9x.info  A  <your-server-ip>
jenkins.dev9x.info   A  <your-server-ip>
```

Hoặc nếu test local, thêm vào `/etc/hosts`:

```
<your-server-ip>  frontend.dev9x.info
<your-server-ip>  jenkins.dev9x.info
```

### 3. Cấu hình SSL Certificates

**QUAN TRỌNG:** Cho production, LUÔN sử dụng Let's Encrypt hoặc CA uy tín. KHÔNG dùng self-signed certificates.

#### Option A: Self-Signed (CHỈ cho Development/Testing)

```bash
# Tạo self-signed certificates
bash scripts/generate-self-signed-ssl.sh

# Reload nginx
docker compose exec nginx nginx -s reload
```

**Lưu ý:** Self-signed certificates KHÔNG phù hợp cho production và sẽ hiển thị cảnh báo trong trình duyệt.

#### Option B: Let's Encrypt (Production - BẮT BUỘC)

Xem hướng dẫn chi tiết trong `nginx/conf.d/ssl-setup.md`

**Bước 1: Cài đặt Certbot**

```bash
# Ubuntu/Debian
sudo apt-get update
sudo apt-get install certbot

# Hoặc sử dụng snap (khuyến nghị)
sudo snap install --classic certbot
sudo ln -sf /snap/bin/certbot /usr/bin/certbot
```

**Bước 2: Dừng nginx tạm thời để certbot có thể bind port 80**

```bash
# Dừng nginx container
docker compose stop nginx
```

**Bước 3: Lấy certificates**

```bash
# Lấy certificates cho cả 2 domain
sudo certbot certonly --standalone \
  -d frontend.dev9x.info \
  -d jenkins.dev9x.info \
  --email admin@dev9x.info \
  --agree-tos \
  --non-interactive
```

**Bước 4: Copy certificates vào thư mục nginx/ssl/**

```bash
# Tạo thư mục nếu chưa có
mkdir -p nginx/ssl

# Copy certificates cho frontend
sudo cp /etc/letsencrypt/live/frontend.dev9x.info/fullchain.pem nginx/ssl/frontend.dev9x.info.crt
sudo cp /etc/letsencrypt/live/frontend.dev9x.info/privkey.pem nginx/ssl/frontend.dev9x.info.key

# Copy certificates cho jenkins
sudo cp /etc/letsencrypt/live/jenkins.dev9x.info/fullchain.pem nginx/ssl/jenkins.dev9x.info.crt
sudo cp /etc/letsencrypt/live/jenkins.dev9x.info/privkey.pem nginx/ssl/jenkins.dev9x.info.key

# Copy default certificate (sử dụng một trong các cert có sẵn)
sudo cp nginx/ssl/frontend.dev9x.info.crt nginx/ssl/default.crt
sudo cp nginx/ssl/frontend.dev9x.info.key nginx/ssl/default.key

# Set permissions
sudo chmod 644 nginx/ssl/*.crt
sudo chmod 600 nginx/ssl/*.key
sudo chown $USER:$USER nginx/ssl/*
```

**Bước 5: Khởi động lại nginx**

```bash
docker compose start nginx
docker compose exec nginx nginx -s reload
```

**Bước 6: Thiết lập auto-renewal**

Xem phần "Auto-renewal SSL (Let's Encrypt)" bên dưới.

### 4. Khởi động Services

```bash
# Khởi động tất cả services
docker compose up -d

# Kiểm tra trạng thái
docker compose ps

# Xem logs
docker compose logs -f
```

### 5. Kiểm tra Production Readiness

**Chạy script kiểm tra tự động:**

```bash
bash scripts/check-production-ready.sh
```

Script sẽ kiểm tra:
- Docker và Docker Compose
- SSL Certificates (cảnh báo nếu là self-signed)
- Nginx Configuration
- Docker Compose Configuration
- Network Security
- Services Status
- Backup Configuration

**Kiểm tra thủ công:**

```bash
# Test cấu hình nginx
docker compose exec nginx nginx -t

# Kiểm tra SSL
openssl s_client -connect frontend.dev9x.info:443 -servername frontend.dev9x.info
openssl s_client -connect jenkins.dev9x.info:443 -servername jenkins.dev9x.info

# Test HTTP redirect (phải redirect sang HTTPS)
curl -I http://frontend.dev9x.info
curl -I http://jenkins.dev9x.info

# Kiểm tra security headers
curl -I https://frontend.dev9x.info | grep -i "strict-transport-security"
curl -I https://jenkins.dev9x.info/jenkins | grep -i "strict-transport-security"

# Kiểm tra tất cả services healthy
docker compose ps
```

**Xem Production Checklist:**

Trước khi deploy, xem file `PRODUCTION-CHECKLIST.md` để đảm bảo tất cả các mục đã được hoàn thành.

### 6. Truy cập

- **Frontend**: Mở trình duyệt và truy cập `https://frontend.dev9x.info`
- **Jenkins**: Mở trình duyệt và truy cập `https://jenkins.dev9x.info/jenkins`

## Cấu hình Firewall

**QUAN TRỌNG:** Chỉ mở ports 80 và 443. Đóng tất cả ports khác để bảo mật.

### Ubuntu/Debian với UFW (Khuyến nghị)

```bash
# Kiểm tra trạng thái firewall
sudo ufw status

# Cho phép SSH trước (nếu chưa có)
sudo ufw allow 22/tcp

# Cho phép HTTP và HTTPS
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp

# Kích hoạt firewall
sudo ufw enable

# Kiểm tra lại
sudo ufw status verbose
```

### Với iptables

```bash
# Cho phép HTTP và HTTPS
sudo iptables -A INPUT -p tcp --dport 80 -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 443 -j ACCEPT

# Lưu rules (tùy thuộc vào distribution)
sudo iptables-save | sudo tee /etc/iptables/rules.v4
```

### Kiểm tra Firewall

```bash
# Kiểm tra ports đang listen
sudo netstat -tlnp | grep -E ':(80|443)'

# Hoặc với ss
sudo ss -tlnp | grep -E ':(80|443)'
```

## Auto-renewal SSL (Let's Encrypt)

**QUAN TRỌNG:** Thiết lập auto-renewal là BẮT BUỘC cho production để tránh certificate hết hạn.

### Cách 1: Sử dụng Certbot Timer (Khuyến nghị cho systemd)

```bash
# Kiểm tra certbot timer
sudo systemctl status certbot.timer

# Kích hoạt timer nếu chưa chạy
sudo systemctl enable certbot.timer
sudo systemctl start certbot.timer
```

### Cách 2: Sử dụng Cron Job

```bash
# Thêm vào crontab
sudo crontab -e

# Thêm dòng này (chạy 2 lần mỗi ngày để đảm bảo renewal)
0 2,14 * * * certbot renew --quiet --deploy-hook "cd /path/to/devops-server && docker compose exec -T nginx nginx -s reload"
```

**Lưu ý:** Thay `/path/to/devops-server` bằng đường dẫn thực tế đến thư mục project của bạn.

### Kiểm tra Auto-renewal

```bash
# Test renewal (dry-run)
sudo certbot renew --dry-run

# Xem lịch sử renewal
sudo certbot certificates
```

### Monitoring Certificate Expiration

Thiết lập monitoring để cảnh báo khi certificate sắp hết hạn:

```bash
# Kiểm tra ngày hết hạn
openssl x509 -in nginx/ssl/frontend.dev9x.info.crt -noout -enddate
openssl x509 -in nginx/ssl/jenkins.dev9x.info.crt -noout -enddate
```

Let's Encrypt certificates có thời hạn 90 ngày. Auto-renewal sẽ tự động renew khi còn 30 ngày.

## Maintenance

### Reload nginx sau khi thay đổi config

```bash
docker compose exec nginx nginx -t  # Test config
docker compose exec nginx nginx -s reload  # Reload
```

### Backup Jenkins data

**QUAN TRỌNG:** Thiết lập backup tự động và test restore process định kỳ.

**Backup thủ công:**

```bash
# Backup với timestamp
tar -czf jenkins-backup-$(date +%Y%m%d-%H%M%S).tar.gz jenkins/data/

# Backup với encryption (khuyến nghị)
tar -czf - jenkins/data/ | gpg --symmetric --cipher-algo AES256 -o jenkins-backup-$(date +%Y%m%d).tar.gz.gpg
```

**Restore:**

```bash
# Dừng Jenkins
docker compose stop jenkins

# Restore từ backup
tar -xzf jenkins-backup-YYYYMMDD.tar.gz

# Hoặc restore từ encrypted backup
gpg --decrypt jenkins-backup-YYYYMMDD.tar.gz.gpg | tar -xzf -

# Khởi động lại
docker compose start jenkins
```

**Thiết lập Backup tự động:**

```bash
# Tạo script backup
cat > scripts/backup-jenkins.sh << 'EOF'
#!/bin/bash
BACKUP_DIR="/path/to/backups"
mkdir -p "$BACKUP_DIR"
tar -czf "$BACKUP_DIR/jenkins-backup-$(date +%Y%m%d-%H%M%S).tar.gz" jenkins/data/
# Xóa backups cũ hơn 30 ngày
find "$BACKUP_DIR" -name "jenkins-backup-*.tar.gz" -mtime +30 -delete
EOF

chmod +x scripts/backup-jenkins.sh

# Thêm vào crontab (backup hàng ngày lúc 2 AM)
# crontab -e
# 0 2 * * * /path/to/devops-server/scripts/backup-jenkins.sh
```

### Update services

```bash
# Pull images mới nhất
docker compose pull

# Restart services
docker compose up -d
```

## Troubleshooting

### Nginx không start

```bash
# Kiểm tra logs
docker compose logs nginx

# Test config
docker compose exec nginx nginx -t

# Kiểm tra SSL certificates
ls -la nginx/ssl/
```

### SSL certificate errors

```bash
# Kiểm tra certificates
openssl x509 -in nginx/ssl/frontend.dev9x.info.crt -text -noout

# Kiểm tra permissions
ls -la nginx/ssl/
```

### Jenkins không truy cập được

```bash
# Kiểm tra logs
docker compose logs jenkins

# Kiểm tra health
docker compose ps jenkins

# Kiểm tra network
docker compose exec jenkins curl -I http://localhost:8080/jenkins/login
```

## Tài liệu tham khảo

- [Nginx Documentation](https://nginx.org/en/docs/)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [Jenkins Documentation](https://www.jenkins.io/doc/)
- [Let's Encrypt Documentation](https://letsencrypt.org/docs/)

