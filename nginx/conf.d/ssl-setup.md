# Hướng dẫn cấu hình SSL Certificates

## Cấu trúc thư mục SSL

Đặt các file SSL certificates vào thư mục `nginx/ssl/`:

```
nginx/ssl/
├── frontend.dev9x.info.crt      # SSL certificate cho frontend
├── frontend.dev9x.info.key      # Private key cho frontend
├── jenkins.dev9x.info.crt       # SSL certificate cho jenkins
├── jenkins.dev9x.info.key       # Private key cho jenkins
└── default.crt                  # Default certificate (optional)
└── default.key                  # Default key (optional)
```

## Cách 1: Sử dụng Let's Encrypt (Khuyến nghị cho production)

### Cài đặt Certbot

```bash
# Trên Ubuntu/Debian
sudo apt-get update
sudo apt-get install certbot

# Hoặc sử dụng Docker
docker run -it --rm \
  -v ./nginx/ssl:/etc/letsencrypt \
  certbot/certbot certonly --standalone \
  -d frontend.dev9x.info \
  -d jenkins.dev9x.info
```

### Lấy certificates

```bash
# Tạo certificates cho cả 2 domain
sudo certbot certonly --standalone \
  -d frontend.dev9x.info \
  -d jenkins.dev9x.info

# Certificates sẽ được lưu tại:
# /etc/letsencrypt/live/frontend.dev9x.info/fullchain.pem
# /etc/letsencrypt/live/frontend.dev9x.info/privkey.pem
```

### Copy certificates vào thư mục nginx/ssl

```bash
# Tạo thư mục nếu chưa có
mkdir -p nginx/ssl

# Copy certificates cho frontend
sudo cp /etc/letsencrypt/live/frontend.dev9x.info/fullchain.pem nginx/ssl/frontend.dev9x.info.crt
sudo cp /etc/letsencrypt/live/frontend.dev9x.info/privkey.pem nginx/ssl/frontend.dev9x.info.key

# Copy certificates cho jenkins
sudo cp /etc/letsencrypt/live/jenkins.dev9x.info/fullchain.pem nginx/ssl/jenkins.dev9x.info.crt
sudo cp /etc/letsencrypt/live/jenkins.dev9x.info/privkey.pem nginx/ssl/jenkins.dev9x.info.key

# Set permissions
sudo chmod 644 nginx/ssl/*.crt
sudo chmod 600 nginx/ssl/*.key
sudo chown $USER:$USER nginx/ssl/*
```

### Auto-renewal với Certbot

Tạo cron job để tự động gia hạn:

```bash
# Thêm vào crontab
sudo crontab -e

# Thêm dòng này (chạy mỗi ngày lúc 2:30 AM)
30 2 * * * certbot renew --quiet --deploy-hook "docker compose -f /path/to/docker-compose.yml exec -T nginx nginx -s reload"
```

## Cách 2: Sử dụng Self-Signed Certificate (Cho development/testing)

### Tạo self-signed certificates

```bash
# Tạo thư mục
mkdir -p nginx/ssl

# Tạo certificate cho frontend.dev9x.info
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout nginx/ssl/frontend.dev9x.info.key \
  -out nginx/ssl/frontend.dev9x.info.crt \
  -subj "/CN=frontend.dev9x.info"

# Tạo certificate cho jenkins.dev9x.info
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout nginx/ssl/jenkins.dev9x.info.key \
  -out nginx/ssl/jenkins.dev9x.info.crt \
  -subj "/CN=jenkins.dev9x.info"

# Tạo default certificate (cho default server block)
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout nginx/ssl/default.key \
  -out nginx/ssl/default.crt \
  -subj "/CN=default"

# Set permissions
chmod 644 nginx/ssl/*.crt
chmod 600 nginx/ssl/*.key
```

**Lưu ý:** Self-signed certificates sẽ hiển thị cảnh báo trong trình duyệt. Chỉ dùng cho development/testing.

## Cách 3: Sử dụng certificates từ nhà cung cấp khác

Nếu bạn có SSL certificates từ nhà cung cấp khác (Cloudflare, AWS Certificate Manager, etc.):

1. Đặt file `.crt` và `.key` vào thư mục `nginx/ssl/`
2. Đảm bảo tên file khớp với cấu hình trong `default.conf`
3. Set permissions phù hợp

## Kiểm tra cấu hình SSL

```bash
# Test cấu hình nginx
docker compose exec nginx nginx -t

# Reload nginx sau khi thêm certificates
docker compose exec nginx nginx -s reload

# Kiểm tra SSL với openssl
openssl s_client -connect frontend.dev9x.info:443 -servername frontend.dev9x.info
openssl s_client -connect jenkins.dev9x.info:443 -servername jenkins.dev9x.info
```

## Troubleshooting

### Lỗi: SSL certificate not found
- Kiểm tra file certificates có tồn tại trong `nginx/ssl/`
- Kiểm tra tên file có khớp với cấu hình
- Kiểm tra permissions (crt: 644, key: 600)

### Lỗi: Permission denied
```bash
sudo chmod 644 nginx/ssl/*.crt
sudo chmod 600 nginx/ssl/*.key
```

### Lỗi: Certificate expired
- Let's Encrypt certificates hết hạn sau 90 ngày
- Đảm bảo auto-renewal đang hoạt động
- Hoặc renew thủ công: `sudo certbot renew`

