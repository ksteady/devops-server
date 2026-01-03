# Security Notes và Best Practices

## Important Security Considerations

### Jenkins Docker Socket Access

**Current Configuration:**
- Jenkins đang chạy với `user: root` để có thể truy cập Docker socket
- Đây là một security risk trong production

**Recommended Solutions:**

#### Option 1: Docker Socket Proxy (Khuyến nghị)
Sử dụng `docker-socket-proxy` để giới hạn quyền truy cập Docker:

```yaml
docker-socket-proxy:
  image: tecnativa/docker-socket-proxy
  container_name: docker-socket-proxy
  volumes:
    - /var/run/docker.sock:/var/run/docker.sock:ro
  environment:
    CONTAINERS: 1
    IMAGES: 1
    AUTH: 1
    BUILD: 1
    EXEC: 1
  networks:
    - proxy-network

jenkins:
  # ... other config
  volumes:
    - ./jenkins/data:/var/jenkins_home
    - docker-socket-proxy:/var/run/docker.sock:ro  # Use proxy instead
```

#### Option 2: Jenkins Agent Nodes
Sử dụng Jenkins agents để chạy Docker builds thay vì trên master node.

#### Option 3: Docker-in-Docker (DinD)
Sử dụng Docker-in-Docker container, nhưng có overhead và security concerns.

#### Option 4: Rootless Docker
Cấu hình rootless Docker trên host, nhưng phức tạp hơn.

**Recommendation:** Sử dụng Option 1 (Docker Socket Proxy) cho production.

### SSL/TLS Best Practices

1. **Luôn sử dụng Let's Encrypt hoặc CA uy tín** - KHÔNG dùng self-signed trong production
2. **OCSP Stapling** - Đã được cấu hình, nhưng cần đảm bảo `ssl_trusted_certificate` trỏ đúng file fullchain
3. **Certificate Monitoring** - Thiết lập alerting cho certificate expiration
4. **Auto-renewal** - Đảm bảo Let's Encrypt certificates được renew tự động

### Rate Limiting

Rate limiting đã được cấu hình:
- General: 10 requests/second với burst 20
- Jenkins: 5 requests/second với burst 10

Điều chỉnh theo nhu cầu thực tế của bạn.

### Security Headers

Các security headers đã được cấu hình:
- `Strict-Transport-Security` - Force HTTPS
- `X-Frame-Options` - Prevent clickjacking
- `X-Content-Type-Options` - Prevent MIME sniffing
- `X-XSS-Protection` - XSS protection
- `Referrer-Policy` - Control referrer information
- `Content-Security-Policy` - XSS protection
- `Permissions-Policy` - Feature permissions

### Container Security

1. **Read-only filesystems** - Đã áp dụng cho frontend
2. **No new privileges** - Đã bật cho tất cả containers
3. **Resource limits** - Đã thiết lập để prevent resource exhaustion
4. **Logging** - Log rotation đã được cấu hình

### Network Security

1. **Firewall** - Chỉ mở ports 80 và 443
2. **Private network** - Containers giao tiếp qua private network
3. **Default server block** - Block các domain không khớp

### Jenkins Security Hardening

1. **Authentication** - Luôn sử dụng strong authentication
2. **Authorization** - Sử dụng Role-Based Access Control (RBAC)
3. **CSRF Protection** - Đã được bật mặc định
4. **Plugin Security** - Chỉ cài plugins từ trusted sources
5. **Regular Updates** - Giữ Jenkins và plugins up-to-date

### Backup Security

1. **Encryption** - Encrypt backups khi lưu trữ
2. **Access Control** - Giới hạn quyền truy cập backup files
3. **Off-site Storage** - Lưu backups ở location khác
4. **Testing** - Test restore process định kỳ

## Security Audit Checklist

Trước khi deploy production, kiểm tra:

- [ ] Tất cả services không chạy với root (trừ khi cần thiết)
- [ ] Docker socket access được giới hạn
- [ ] SSL certificates từ CA uy tín
- [ ] Rate limiting được cấu hình phù hợp
- [ ] Security headers đầy đủ
- [ ] Firewall rules đã được thiết lập
- [ ] Logging và monitoring đã được cấu hình
- [ ] Backup và recovery plan đã được test
- [ ] Access controls đã được thiết lập
- [ ] Regular security updates được schedule

## Additional Resources

- [OWASP Top 10](https://owasp.org/www-project-top-ten/)
- [Docker Security Best Practices](https://docs.docker.com/engine/security/)
- [Nginx Security Guide](https://nginx.org/en/docs/http/configuring_https_servers.html)
- [Jenkins Security](https://www.jenkins.io/doc/book/security/)

