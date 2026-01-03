# Jenkins Configuration

Thư mục này chứa dữ liệu và cấu hình của Jenkins.

## Cấu trúc

```
jenkins/
├── data/              # Dữ liệu Jenkins (jobs, plugins, configs)
└── README.md          # File này
```

## Lấy Initial Admin Password

Khi Jenkins khởi động lần đầu, bạn cần lấy initial admin password:

```bash
# Cách 1: Xem trong logs
docker-compose logs jenkins | grep -A 5 "Please use the following password"

# Cách 2: Xem trong file
cat jenkins/data/secrets/initialAdminPassword

# Cách 3: Exec vào container
docker-compose exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
```

## Truy cập Jenkins

1. Thêm vào `/etc/hosts`:
```
127.0.0.1  jenkins.localhost
```

2. Truy cập: `http://jenkins.localhost/jenkins`

3. Nhập initial admin password và làm theo hướng dẫn setup

## Cấu hình

### Backup Jenkins Data

```bash
# Backup toàn bộ dữ liệu Jenkins
tar -czf jenkins-backup-$(date +%Y%m%d).tar.gz jenkins/data/
```

### Restore Jenkins Data

```bash
# Dừng Jenkins
docker-compose stop jenkins

# Restore từ backup
tar -xzf jenkins-backup-YYYYMMDD.tar.gz

# Khởi động lại
docker-compose start jenkins
```

### Reset Jenkins (Xóa tất cả dữ liệu)

```bash
# Dừng và xóa container
docker-compose stop jenkins
docker-compose rm jenkins

# Xóa dữ liệu
rm -rf jenkins/data/*

# Khởi động lại
docker-compose up -d jenkins
```

## Lưu ý

- Thư mục `data/` được gitignore để không commit dữ liệu nhạy cảm
- Đảm bảo backup thư mục `data/` thường xuyên
- Jenkins data có thể khá lớn, đảm bảo có đủ dung lượng ổ đĩa

