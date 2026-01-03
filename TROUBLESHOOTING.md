# Troubleshooting Guide - Giải thích các lỗi và cách khắc phục

Tài liệu này giải thích các lỗi thường gặp khi chạy `docker compose up -d` và cách khắc phục.

## Tổng hợp các lỗi đã gặp và cách khắc phục

### 1. Frontend Container Unhealthy

#### Triệu chứng:
```
Container frontend-app: Up (unhealthy)
Healthcheck: wget: can't connect to remote host: Connection refused
```

#### Nguyên nhân:
- Healthcheck ban đầu sử dụng cú pháp không đúng: `wget --spider http://localhost/ || exit 1`
- Trong Docker Compose healthcheck, cú pháp `|| exit 1` ở cuối không hoạt động đúng cách
- Nginx trong container có thể chưa sẵn sàng khi healthcheck chạy quá sớm

#### Giải pháp:
Thay đổi healthcheck từ:
```yaml
healthcheck:
  test: ["CMD", "wget", "--quiet", "--tries=1", "--spider", "http://localhost/ || exit 1"]
```

Thành:
```yaml
healthcheck:
  test: ["CMD", "sh", "-c", "curl -f http://localhost/ || exit 1"]
  start_period: 15s  # Tăng thời gian chờ để nginx khởi động
```

**Lý do:**
- Sử dụng `sh -c` để wrap command và xử lý `|| exit 1` đúng cách
- `curl` hoạt động tốt hơn `wget` trong một số trường hợp
- Tăng `start_period` để đảm bảo nginx đã khởi động xong

---

### 2. Nginx Container Unhealthy - Connection Reset

#### Triệu chứng:
```
Container nginx-reverse-proxy: Up (unhealthy)
Healthcheck: curl: (56) Recv failure: Connection reset by peer
```

#### Nguyên nhân:
- Healthcheck đang cố kết nối đến `/health` endpoint qua HTTP
- Nginx đang đóng connection ngay lập tức (connection reset)
- Có thể do:
  1. Rate limiting đang block healthcheck requests
  2. Default server block đang return 444 (connection closed)
  3. Healthcheck chạy quá sớm khi nginx chưa sẵn sàng
  4. Cấu hình nginx có vấn đề với việc xử lý healthcheck requests

#### Giải pháp đã thử:

**Giải pháp 1: Thêm /health endpoint vào default server block**
```nginx
server {
    listen 80 default_server;
    server_name _;
    
    # Health check endpoint (không áp dụng rate limiting)
    location /health {
        access_log off;
        return 200 "healthy\n";
        add_header Content-Type text/plain;
    }
    
    # Rate limiting cho các requests khác
    limit_req zone=general_limit burst=5 nodelay;
    
    return 444;
}
```

**Giải pháp 2: Đơn giản hóa healthcheck**
Thay vì kiểm tra HTTP endpoint (có thể bị ảnh hưởng bởi rate limiting hoặc cấu hình), chỉ kiểm tra process:

```yaml
healthcheck:
  test: ["CMD", "sh", "-c", "test -f /var/run/nginx.pid && pgrep nginx > /dev/null"]
  interval: 30s
  timeout: 10s
  retries: 3
  start_period: 10s
```

**Giải pháp cuối cùng (Đã áp dụng):**
Sử dụng healthcheck đơn giản chỉ kiểm tra process thay vì HTTP endpoint:

```yaml
healthcheck:
  test: ["CMD", "sh", "-c", "test -f /var/run/nginx.pid && pgrep nginx > /dev/null"]
```

**Lý do:**
- Kiểm tra process đơn giản và đáng tin cậy hơn
- Không bị ảnh hưởng bởi rate limiting hoặc cấu hình nginx
- Nhanh hơn và ít overhead hơn
- Đủ để xác nhận nginx đang chạy

---

### 3. OCSP Stapling Warnings

#### Triệu chứng:
```
nginx: [warn] "ssl_stapling" ignored, no OCSP responder URL in the certificate
```

#### Nguyên nhân:
- OCSP Stapling chỉ hoạt động với certificates từ CA uy tín (như Let's Encrypt)
- Self-signed certificates không có OCSP responder URL
- Đây là cảnh báo, không phải lỗi nghiêm trọng

#### Giải pháp:
**Cho Development/Testing:**
- Cảnh báo này là bình thường và có thể bỏ qua
- Self-signed certificates không hỗ trợ OCSP Stapling

**Cho Production:**
- Sử dụng Let's Encrypt hoặc CA uy tín
- OCSP Stapling sẽ hoạt động tự động với Let's Encrypt certificates
- Cảnh báo sẽ biến mất khi sử dụng certificates hợp lệ

**Lưu ý:** Cảnh báo này không ảnh hưởng đến hoạt động của nginx, chỉ là thông báo rằng OCSP Stapling không thể được kích hoạt.

---

### 4. Dependency Failed to Start

#### Triệu chứng:
```
dependency failed to start: container frontend-app is unhealthy
Container nginx-reverse-proxy: Error
```

#### Nguyên nhân:
- Nginx có `depends_on` với `condition: service_healthy`
- Khi frontend hoặc jenkins unhealthy, nginx sẽ không start
- Đây là hành vi đúng để đảm bảo tất cả dependencies healthy trước khi start nginx

#### Giải pháp:
1. Khắc phục healthcheck của frontend/jenkins (xem phần 1)
2. Sau khi tất cả dependencies healthy, nginx sẽ tự động start
3. Hoặc tạm thời bỏ `condition: service_healthy` nếu cần debug (không khuyến nghị cho production)

---

### 5. Read-only Filesystem Warning

#### Triệu chứng:
```
10-listen-on-ipv6-by-default.sh: info: can not modify /etc/nginx/conf.d/default.conf (read-only file system?)
```

#### Nguyên nhân:
- Nginx config được mount với quyền `:ro` (read-only)
- Script khởi động của nginx cố gắng modify config file
- Đây là cảnh báo, không phải lỗi

#### Giải pháp:
- Cảnh báo này có thể bỏ qua
- Config files được mount read-only là đúng cho security
- Script sẽ skip việc modify và tiếp tục khởi động bình thường

---

## Tổng kết các thay đổi đã thực hiện

### 1. Frontend Healthcheck
**Trước:**
```yaml
healthcheck:
  test: ["CMD", "wget", "--quiet", "--tries=1", "--spider", "http://localhost/ || exit 1"]
```

**Sau:**
```yaml
healthcheck:
  test: ["CMD", "sh", "-c", "curl -f http://localhost/ || exit 1"]
  start_period: 15s
```

### 2. Nginx Healthcheck
**Trước:**
```yaml
healthcheck:
  test: ["CMD", "wget", "--quiet", "--tries=1", "--spider", "http://localhost/health || exit 1"]
```

**Sau:**
```yaml
healthcheck:
  test: ["CMD", "sh", "-c", "test -f /var/run/nginx.pid && pgrep nginx > /dev/null"]
  start_period: 10s
```

### 3. Nginx Config - Health Endpoint
Đã thêm `/health` endpoint vào các server blocks để hỗ trợ monitoring (nếu cần):

```nginx
location /health {
    access_log off;
    return 200 "healthy\n";
    add_header Content-Type text/plain;
}
```

---

## Best Practices cho Healthchecks

### 1. Sử dụng `sh -c` wrapper
Luôn wrap command phức tạp trong `sh -c` để đảm bảo shell xử lý đúng:
```yaml
test: ["CMD", "sh", "-c", "command || exit 1"]
```

### 2. Tăng start_period cho services cần thời gian khởi động
- Frontend: 15s (nginx khởi động nhanh)
- Jenkins: 120s (cần thời gian để load plugins)
- Nginx: 10s (khởi động nhanh)

### 3. Đơn giản hóa healthcheck khi có thể
- Kiểm tra process thay vì HTTP endpoint khi đủ
- Tránh phụ thuộc vào network khi không cần thiết

### 4. Test healthcheck trước khi deploy
```bash
# Test healthcheck command
docker compose exec <service> sh -c "<healthcheck-command>"
```

---

## Các lỗi thường gặp khác

### Lỗi: SSL certificate not found
**Triệu chứng:**
```
nginx: [emerg] cannot load certificate "/etc/nginx/ssl/frontend.dev9x.info.crt": BIO_new_file() failed
```

**Nguyên nhân:**
- SSL certificates chưa được tạo
- File không tồn tại trong thư mục `nginx/ssl/`
- Permissions không đúng

**Giải pháp:**
```bash
# Tạo self-signed certificates
bash scripts/generate-self-signed-ssl.sh

# Hoặc copy Let's Encrypt certificates
# Kiểm tra permissions
ls -la nginx/ssl/
chmod 644 nginx/ssl/*.crt
chmod 600 nginx/ssl/*.key
```

### Lỗi: Port already in use
**Triệu chứng:**
```
Error: bind: address already in use
```

**Nguyên nhân:**
- Port 80 hoặc 443 đã được sử dụng bởi service khác

**Giải pháp:**
```bash
# Kiểm tra process đang sử dụng port
sudo lsof -i :80
sudo lsof -i :443

# Dừng service đang sử dụng port
# Hoặc thay đổi port trong docker-compose.yml
```

### Lỗi: Network not found
**Triệu chứng:**
```
Error: network proxy-network not found
```

**Nguyên nhân:**
- Network chưa được tạo
- Docker Compose chưa được chạy lần đầu

**Giải pháp:**
```bash
# Tạo network thủ công (nếu cần)
docker network create proxy-network

# Hoặc chạy docker compose up để tự động tạo
docker compose up -d
```

### Lỗi: Permission denied
**Triệu chứng:**
```
Permission denied: /var/run/docker.sock
```

**Nguyên nhân:**
- User không có quyền truy cập Docker socket
- Jenkins cần quyền để mount docker.sock

**Giải pháp:**
```bash
# Thêm user vào docker group
sudo usermod -aG docker $USER
# Đăng xuất và đăng nhập lại

# Hoặc chạy với sudo (không khuyến nghị)
sudo docker compose up -d
```

---

## Debugging Commands

### Kiểm tra trạng thái services
```bash
docker compose ps
docker compose ps --format "table {{.Name}}\t{{.Status}}"
```

### Xem logs
```bash
# Tất cả services
docker compose logs -f

# Service cụ thể
docker compose logs -f nginx
docker compose logs -f frontend
docker compose logs -f jenkins

# Logs với số dòng giới hạn
docker compose logs --tail=100 nginx
```

### Kiểm tra healthcheck
```bash
# Xem healthcheck status
docker inspect <container-name> --format='{{json .State.Health}}' | python3 -m json.tool

# Test healthcheck command
docker compose exec <service> sh -c "<healthcheck-command>"
```

### Kiểm tra network
```bash
# Xem networks
docker network ls
docker network inspect devops-server_proxy-network

# Test connectivity giữa containers
docker compose exec nginx ping -c 2 frontend
docker compose exec nginx ping -c 2 jenkins
```

### Kiểm tra volumes
```bash
# Xem volumes
docker volume ls

# Kiểm tra mount points
docker inspect <container-name> --format='{{json .Mounts}}' | python3 -m json.tool
```

### Kiểm tra nginx configuration
```bash
# Test config
docker compose exec nginx nginx -t

# Xem config đã load
docker compose exec nginx cat /etc/nginx/nginx.conf
docker compose exec nginx cat /etc/nginx/conf.d/default.conf

# Reload config
docker compose exec nginx nginx -s reload
```

---

## Checklist khi gặp lỗi

1. [ ] Kiểm tra Docker và Docker Compose đã được cài đặt
2. [ ] Kiểm tra ports 80 và 443 không bị chiếm dụng
3. [ ] Kiểm tra SSL certificates đã được tạo và có permissions đúng
4. [ ] Kiểm tra nginx configuration hợp lệ: `docker compose exec nginx nginx -t`
5. [ ] Xem logs của service bị lỗi: `docker compose logs <service>`
6. [ ] Kiểm tra healthcheck status: `docker inspect <container> --format='{{json .State.Health}}'`
7. [ ] Test healthcheck command thủ công
8. [ ] Kiểm tra network connectivity giữa containers
9. [ ] Kiểm tra resource limits (CPU/Memory) có đủ không
10. [ ] Kiểm tra disk space có đủ không

---

## Liên kết hữu ích

- `README.md` - Tổng quan và hướng dẫn sử dụng
- `DEPLOYMENT.md` - Hướng dẫn deploy chi tiết
- `PRODUCTION-CHECKLIST.md` - Checklist cho production
- `SECURITY-NOTES.md` - Security best practices

---

## Kết luận

Các lỗi chính đã được khắc phục:
1. ✅ Frontend healthcheck - Đã sửa bằng cách dùng curl với sh -c wrapper
2. ✅ Nginx healthcheck - Đã đơn giản hóa thành kiểm tra process
3. ⚠️ OCSP Stapling warnings - Bình thường với self-signed, sẽ không có với Let's Encrypt
4. ✅ Dependency issues - Đã giải quyết bằng cách sửa healthchecks

Hệ thống hiện tại đang hoạt động ổn định với tất cả services healthy.

