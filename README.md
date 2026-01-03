# Nginx Reverse Proxy với Docker Compose - Production Ready

Cấu hình nginx reverse proxy sử dụng Docker Compose để phục vụ ứng dụng frontend và Jenkins CI/CD với các tính năng bảo mật và tối ưu cho production.

## Tính năng Production-Ready

- SSL/TLS với OCSP Stapling
- Security Headers đầy đủ (HSTS, CSP, XSS Protection, etc.)
- Rate Limiting và DDoS Protection
- Resource Limits cho tất cả containers
- Health Checks cho tất cả services
- Log Rotation và Logging Configuration
- Container Security Hardening
- HTTP/2 Support
- Gzip Compression
- Auto HTTP to HTTPS Redirect

## Cấu trúc thư mục

```
devops-server/
├── docker-compose.yml          # File cấu hình Docker Compose
├── .env.example                # Template cho environment variables
├── PRODUCTION-CHECKLIST.md     # Checklist cho production deployment
├── SECURITY-NOTES.md          # Security notes và best practices
├── DEPLOYMENT.md              # Hướng dẫn deploy chi tiết
├── scripts/
│   ├── install-docker.sh       # Script cài đặt Docker chi tiết
│   ├── install-docker-quick.sh # Script cài đặt Docker nhanh
│   ├── uninstall-docker.sh     # Script gỡ cài đặt Docker
│   └── generate-self-signed-ssl.sh # Script tạo self-signed SSL
├── nginx/
│   ├── nginx.conf              # File cấu hình nginx chính
│   ├── conf.d/
│   │   ├── default.conf        # Cấu hình reverse proxy với SSL
│   │   └── ssl-setup.md        # Hướng dẫn cấu hình SSL
│   ├── ssl/                    # Thư mục chứa SSL certificates
│   └── logs/                   # Thư mục chứa logs
├── frontend/
│   └── index.html              # File frontend chính
└── jenkins/
    └── data/                   # Thư mục lưu dữ liệu Jenkins
```

## Cài đặt Docker và Docker Compose

### Cách 1: Sử dụng script chi tiết (Khuyến nghị)

```bash
# Cấp quyền thực thi
chmod +x scripts/install-docker.sh

# Chạy với quyền sudo
sudo bash scripts/install-docker.sh
```

### Cách 2: Sử dụng script nhanh

```bash
# Cấp quyền thực thi
chmod +x scripts/install-docker-quick.sh

# Chạy với quyền sudo
sudo bash scripts/install-docker-quick.sh
```

### Kiểm tra cài đặt

```bash
# Kiểm tra Docker
docker --version

# Kiểm tra Docker Compose (plugin - khuyến nghị)
docker compose version

# Test Docker
docker run hello-world
```

**Lưu ý:** Sau khi cài đặt, bạn có thể cần đăng xuất và đăng nhập lại để sử dụng Docker không cần `sudo`.

## Cách sử dụng

### 1. Khởi động services

```bash
docker compose up -d
```

Sau khi khởi động, truy cập qua nginx reverse proxy:

- **Frontend**: `https://frontend.dev9x.info`
- **Jenkins**: `https://jenkins.dev9x.info/jenkins`

**Lưu ý:** 
- Tất cả truy cập đều được điều hướng qua nginx reverse proxy
- HTTP sẽ tự động redirect sang HTTPS
- Jenkins cần vài phút để khởi động lần đầu tiên. Kiểm tra logs:
```bash
docker compose logs -f jenkins
```

### 2. Cấu hình Domain và DNS

Đảm bảo DNS records đã được cấu hình:

```
frontend.dev9x.info  A  <your-server-ip>
jenkins.dev9x.info   A  <your-server-ip>
```

Hoặc nếu test local, thêm vào `/etc/hosts`:

```
127.0.0.1  frontend.dev9x.info
127.0.0.1  jenkins.dev9x.info
```

### 3. Cấu hình SSL Certificates

#### Option A: Self-Signed (Development/Testing)

```bash
# Tạo self-signed certificates
bash scripts/generate-self-signed-ssl.sh

# Reload nginx
docker compose exec nginx nginx -s reload
```

**Lưu ý:** Self-signed certificates sẽ hiển thị cảnh báo trong trình duyệt. **KHÔNG dùng cho production.**

#### Option B: Let's Encrypt (Production - Khuyến nghị)

Xem hướng dẫn chi tiết trong file `nginx/conf.d/ssl-setup.md`

```bash
# Cài đặt certbot
sudo apt-get install certbot

# Lấy certificates
sudo certbot certonly --standalone \
  -d frontend.dev9x.info \
  -d jenkins.dev9x.info

# Copy certificates vào thư mục nginx/ssl/
sudo cp /etc/letsencrypt/live/frontend.dev9x.info/fullchain.pem nginx/ssl/frontend.dev9x.info.crt
sudo cp /etc/letsencrypt/live/frontend.dev9x.info/privkey.pem nginx/ssl/frontend.dev9x.info.key
sudo cp /etc/letsencrypt/live/jenkins.dev9x.info/fullchain.pem nginx/ssl/jenkins.dev9x.info.crt
sudo cp /etc/letsencrypt/live/jenkins.dev9x.info/privkey.pem nginx/ssl/jenkins.dev9x.info.key

# Set permissions
sudo chmod 644 nginx/ssl/*.crt
sudo chmod 600 nginx/ssl/*.key

# Reload nginx
docker compose exec nginx nginx -s reload
```

**Lưu ý:** Với Let's Encrypt, OCSP Stapling sẽ hoạt động tự động.

### 4. Kiểm tra logs

```bash
# Xem logs của nginx
docker compose logs -f nginx

# Xem logs của frontend
docker compose logs -f frontend

# Xem logs của Jenkins
docker compose logs -f jenkins

# Xem logs của tất cả services
docker compose logs -f
```

### 5. Dừng services

```bash
docker compose down
```

### 6. Restart services

```bash
docker compose restart
```

## Cấu hình

### Thay đổi nội dung frontend

Chỉnh sửa các file trong thư mục `frontend/`. Container sẽ tự động reload.

### Cấu hình Jenkins

#### Lấy initial admin password

```bash
# Cách 1: Xem trong logs
docker compose logs jenkins | grep -A 5 "Please use the following password"

# Cách 2: Xem trong file
cat jenkins/data/secrets/initialAdminPassword

# Cách 3: Exec vào container
docker compose exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
```

#### Truy cập Jenkins

1. Truy cập: `https://jenkins.dev9x.info/jenkins`
2. Nhập initial admin password và làm theo hướng dẫn setup

### Kiểm tra SSL Configuration

#### Test SSL ở Local (Development)

Để test SSL configuration ở local với self-signed certificates:

```bash
# 1. Tạo self-signed certificates (nếu chưa có)
bash scripts/generate-self-signed-ssl.sh

# 2. Thêm domain vào /etc/hosts (nếu chưa có)
sudo bash -c 'echo "127.0.0.1  frontend.dev9x.info" >> /etc/hosts'
sudo bash -c 'echo "127.0.0.1  jenkins.dev9x.info" >> /etc/hosts'

# 3. Khởi động services
docker compose up -d

# 4. Chạy script test tự động
bash scripts/test-ssl-local.sh
```

Script test sẽ kiểm tra:
- Nginx configuration
- HTTP to HTTPS redirect
- SSL connection
- HTTPS access
- Security headers
- Certificate details

#### Test thủ công

```bash
# Test cấu hình nginx
docker compose exec nginx nginx -t

# Reload nginx sau khi thay đổi
docker compose exec nginx nginx -s reload

# Kiểm tra SSL với openssl
openssl s_client -connect frontend.dev9x.info:443 -servername frontend.dev9x.info
openssl s_client -connect jenkins.dev9x.info:443 -servername jenkins.dev9x.info

# Kiểm tra security headers
curl -k -I https://frontend.dev9x.info
curl -k -I https://jenkins.dev9x.info/jenkins

# Test HTTP redirect
curl -I http://frontend.dev9x.info
curl -I http://jenkins.dev9x.info
```

#### Test trong trình duyệt

1. Truy cập: `https://frontend.dev9x.info`
2. Truy cập: `https://jenkins.dev9x.info/jenkins`

**Lưu ý:** Với self-signed certificates, trình duyệt sẽ hiển thị cảnh báo bảo mật:
- **Chrome/Edge**: Click "Advanced" -> "Proceed to frontend.dev9x.info (unsafe)"
- **Firefox**: Click "Advanced" -> "Accept the Risk and Continue"
- **Safari**: Click "Show Details" -> "visit this website"

Đây là hành vi bình thường với self-signed certificates và an toàn cho testing local.

## Security Features

### SSL/TLS
- TLS 1.2 và 1.3 only
- Strong cipher suites
- OCSP Stapling (với Let's Encrypt)
- HSTS với preload

### Security Headers
- `Strict-Transport-Security`
- `X-Frame-Options`
- `X-Content-Type-Options`
- `X-XSS-Protection`
- `Content-Security-Policy`
- `Referrer-Policy`
- `Permissions-Policy`

### Rate Limiting
- General: 10 req/s với burst 20
- Jenkins: 5 req/s với burst 10
- Connection limiting

### Container Security
- Resource limits
- No new privileges
- Read-only filesystems (khi có thể)
- Log rotation

## Lưu ý Production

- **Domain**: Tất cả truy cập đều qua nginx reverse proxy với domain:
  - Frontend: `https://frontend.dev9x.info`
  - Jenkins: `https://jenkins.dev9x.info/jenkins`
- **SSL**: 
  - **LUÔN sử dụng Let's Encrypt hoặc CA uy tín cho production**
  - HTTP tự động redirect sang HTTPS
  - Thiết lập auto-renewal cho Let's Encrypt
- **Ports**: Port 80 và 443 được expose ra ngoài, đảm bảo firewall chỉ mở các ports này
- **Security**: 
  - File cấu hình nginx được mount với quyền read-only (`:ro`)
  - SSL certificates nên được giữ bí mật, không commit vào git
  - Xem `SECURITY-NOTES.md` để biết thêm về security considerations
- **Logs**: 
  - Logs được lưu trong thư mục `nginx/logs/`
  - Log rotation đã được cấu hình
- **Jenkins**: 
  - Data được lưu trong `jenkins/data/` - đảm bảo backup thư mục này
  - Container chạy với root để mount docker.sock - xem `SECURITY-NOTES.md` để biết cách cải thiện
  - Khởi động lần đầu có thể mất vài phút để tải plugins

## Production Deployment

Trước khi deploy production, xem các tài liệu sau theo thứ tự:

1. **`PRODUCTION-GUIDE.md`** - Hướng dẫn deploy production từng bước (BẮT ĐẦU TỪ ĐÂY)
2. **`PRODUCTION-CHECKLIST.md`** - Checklist đầy đủ để đảm bảo không bỏ sót
3. **`DEPLOYMENT.md`** - Hướng dẫn deploy chi tiết và maintenance
4. **`SECURITY-NOTES.md`** - Security notes và best practices

### Kiểm tra Production Readiness

Chạy script kiểm tra trước khi deploy:

```bash
bash scripts/check-production-ready.sh
```

Script sẽ kiểm tra và báo cáo tình trạng sẵn sàng của hệ thống.

## Troubleshooting

Xem file `TROUBLESHOOTING.md` để biết chi tiết về các lỗi thường gặp và cách khắc phục.

### Kiểm tra cấu hình nginx

```bash
docker compose exec nginx nginx -t
```

### Xem cấu hình đã load

```bash
docker compose exec nginx cat /etc/nginx/nginx.conf
```

### Restart nginx container

```bash
docker compose restart nginx
```

### Kiểm tra health checks

```bash
docker compose ps
```

### Kiểm tra resource usage

```bash
docker stats
```

### Xem logs

```bash
# Xem logs của tất cả services
docker compose logs -f

# Xem logs của service cụ thể
docker compose logs -f nginx
docker compose logs -f frontend
docker compose logs -f jenkins
```

## Tài liệu tham khảo

- [Nginx Documentation](https://nginx.org/en/docs/)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [Jenkins Documentation](https://www.jenkins.io/doc/)
- [Let's Encrypt Documentation](https://letsencrypt.org/docs/)
- [OWASP Security Headers](https://owasp.org/www-project-secure-headers/)
