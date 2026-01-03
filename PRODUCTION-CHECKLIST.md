# Production Deployment Checklist

## Security Checklist

### SSL/TLS Configuration
- [ ] Sử dụng Let's Encrypt hoặc CA uy tín (KHÔNG dùng self-signed)
- [ ] OCSP Stapling đã được cấu hình và hoạt động
- [ ] SSL certificates không hết hạn trong 30 ngày tới
- [ ] Auto-renewal đã được thiết lập cho Let's Encrypt
- [ ] SSL ciphers chỉ cho phép TLSv1.2 và TLSv1.3
- [ ] SSL session tickets đã tắt

### Network Security
- [ ] Firewall chỉ mở ports 80 và 443
- [ ] SSH access được giới hạn và sử dụng key-based authentication
- [ ] Rate limiting đã được cấu hình
- [ ] DDoS protection đã được thiết lập (nếu có)
- [ ] IP whitelist cho Jenkins admin (nếu cần)

### Container Security
- [ ] Containers không chạy với root user (trừ khi cần thiết)
- [ ] Security options `no-new-privileges` đã được bật
- [ ] Resource limits đã được thiết lập
- [ ] Read-only filesystems đã được áp dụng khi có thể
- [ ] Unnecessary capabilities đã được drop

### Application Security
- [ ] Security headers đã được cấu hình đầy đủ
- [ ] Content Security Policy đã được thiết lập
- [ ] Jenkins đã được cấu hình với authentication
- [ ] Strong passwords đã được thiết lập
- [ ] 2FA đã được bật cho Jenkins (nếu có)

## Monitoring & Logging

### Logging
- [ ] Log rotation đã được cấu hình
- [ ] Log aggregation đã được thiết lập (nếu có)
- [ ] Error logs đang được monitor
- [ ] Access logs đang được phân tích

### Monitoring
- [ ] Health checks đang hoạt động
- [ ] Uptime monitoring đã được thiết lập
- [ ] Resource usage đang được theo dõi
- [ ] Alerting đã được cấu hình cho:
  - [ ] Container down
  - [ ] High CPU/Memory usage
  - [ ] SSL certificate expiration
  - [ ] Disk space low

### Metrics
- [ ] Application metrics đang được thu thập
- [ ] Infrastructure metrics đang được thu thập
- [ ] Dashboard đã được thiết lập

## Backup & Recovery

### Backup Configuration
- [ ] Jenkins data backup đã được thiết lập
- [ ] Backup schedule đã được cấu hình
- [ ] Backup location đã được xác định (off-site)
- [ ] Backup retention policy đã được thiết lập
- [ ] Backup encryption đã được bật

### Recovery Testing
- [ ] Backup restore đã được test thành công
- [ ] Disaster recovery plan đã được document
- [ ] Recovery time objective (RTO) đã được xác định
- [ ] Recovery point objective (RPO) đã được xác định

## Performance

### Optimization
- [ ] Gzip compression đã được bật
- [ ] HTTP/2 đã được bật
- [ ] Caching đã được cấu hình (nếu cần)
- [ ] CDN đã được thiết lập (nếu cần)
- [ ] Database connection pooling đã được tối ưu (nếu có)

### Resource Planning
- [ ] CPU và Memory limits đã được thiết lập phù hợp
- [ ] Disk space đủ cho logs và data
- [ ] Network bandwidth đủ cho traffic dự kiến

## Documentation

### Required Documentation
- [ ] Deployment guide đã được cập nhật
- [ ] Runbook đã được tạo
- [ ] Incident response plan đã được document
- [ ] Contact information đã được cập nhật
- [ ] Escalation procedures đã được định nghĩa

## Maintenance

### Regular Tasks
- [ ] Update schedule đã được định nghĩa
- [ ] Security patches được apply định kỳ
- [ ] Dependency updates được review định kỳ
- [ ] SSL certificate renewal được monitor
- [ ] Log rotation được kiểm tra định kỳ

### Change Management
- [ ] Change management process đã được thiết lập
- [ ] Rollback procedures đã được test
- [ ] Staging environment đã được thiết lập (nếu có)

## Pre-Deployment Verification

### Testing
- [ ] All services start successfully
- [ ] Health checks pass
- [ ] SSL certificates valid
- [ ] Domain DNS resolves correctly
- [ ] HTTP redirects to HTTPS
- [ ] Applications accessible via domains
- [ ] Rate limiting works correctly
- [ ] Security headers present

### Commands to Run

```bash
# Test nginx configuration
docker compose exec nginx nginx -t

# Check all services are healthy
docker compose ps

# Test SSL
openssl s_client -connect frontend.dev9x.info:443 -servername frontend.dev9x.info
openssl s_client -connect jenkins.dev9x.info:443 -servername jenkins.dev9x.info

# Test HTTP redirect
curl -I http://frontend.dev9x.info
curl -I http://jenkins.dev9x.info

# Check security headers
curl -I https://frontend.dev9x.info
curl -I https://jenkins.dev9x.info

# Test rate limiting
for i in {1..20}; do curl -I https://frontend.dev9x.info; done

# Check logs
docker compose logs --tail=100 nginx
docker compose logs --tail=100 jenkins
```

## Post-Deployment

### Immediate Checks (First 24 hours)
- [ ] Monitor error rates
- [ ] Check resource usage
- [ ] Verify backups running
- [ ] Test all functionality
- [ ] Monitor SSL certificate status

### Weekly Reviews
- [ ] Review logs for anomalies
- [ ] Check backup success rates
- [ ] Review resource usage trends
- [ ] Update documentation if needed

## Support Information

- **On-call Engineer**: [Name] - [Contact]
- **Escalation Path**: [Details]
- **Emergency Contacts**: [List]

## Useful Links

- Monitoring Dashboard: [URL]
- Log Aggregation: [URL]
- Documentation: [URL]
- Runbook: [URL]

