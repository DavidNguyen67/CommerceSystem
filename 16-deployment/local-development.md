# Chạy Identity trên máy phát triển

## Chuẩn bị

- Cài JDK 21, Maven và Docker Compose. Chạy các lệnh từ thư mục gốc chứa `pom.xml`.
- Kiểm tra `projects/` có đủ tám module. Repo hiện bỏ qua thư mục này trong Git, nên cần workspace có sẵn mã nguồn để chạy Maven.
- Dùng PostgreSQL 16 và Redis cho smoke test. Bật RedisBloom nếu muốn giữ cấu hình Bloom filter mặc định của Identity.

## Khởi động hạ tầng và migrate database

Các lệnh dưới đây tạo container PostgreSQL và Redis Stack riêng, chỉ publish cổng trên loopback. Tên container và thông tin đăng nhập dành riêng cho lần thiết lập này. Nếu đã có PostgreSQL và Redis local, dùng thông tin kết nối tương ứng và bỏ qua hai lệnh `docker run`. Redis Stack nhận tùy chọn cấu hình qua `REDIS_ARGS`. [Hướng dẫn Redis Stack](https://redis.io/docs/latest/operate/oss_and_stack/install/archive/install-stack/docker/)

```powershell
$env:DB_HOST = '127.0.0.1'
$env:DB_PORT = '5432'
$env:DB_NAME = 'commerce'
$env:DB_USERNAME = 'commerce_local'
$env:DB_PASSWORD = [guid]::NewGuid().ToString('N')
$env:REDIS_HOST = '127.0.0.1'
$env:REDIS_PORT = '6379'
$env:REDIS_PASSWORD = [guid]::NewGuid().ToString('N')

$env:POSTGRES_DB = $env:DB_NAME
$env:POSTGRES_USER = $env:DB_USERNAME
$env:POSTGRES_PASSWORD = $env:DB_PASSWORD
$env:REDIS_ARGS = "--requirepass $env:REDIS_PASSWORD"
docker run -d --name commerce-local-postgres -p 127.0.0.1:5432:5432 `
    -e POSTGRES_DB -e POSTGRES_USER -e POSTGRES_PASSWORD postgres:16-alpine
docker run -d --name commerce-local-redis -p 127.0.0.1:6379:6379 `
    -e REDIS_ARGS redis/redis-stack-server:latest

docker exec commerce-local-postgres pg_isready -h 127.0.0.1 -d $env:DB_NAME -U $env:DB_USERNAME
```

Sau khi PostgreSQL báo `accepting connections`, chạy Flyway trong cùng phiên PowerShell. Các biến `FLYWAY_*` đặt kết nối đích cho Maven plugin. [Thứ tự ưu tiên cấu hình Flyway](https://documentation.red-gate.com/flyway/reference/usage/maven-goal#overriding-order)

```powershell
$env:FLYWAY_URL = "jdbc:postgresql://$($env:DB_HOST):$($env:DB_PORT)/$($env:DB_NAME)"
$env:FLYWAY_USER = $env:DB_USERNAME
$env:FLYWAY_PASSWORD = $env:DB_PASSWORD
mvn -pl projects/common-model flyway:migrate
```

Nếu dùng Redis thường, đặt `$env:BLOOM_FILTER_ENABLED = 'false'` trong phiên chạy Identity. [Các migration `V1`–`V11`](../07-database/erd-and-data-models.md#62-danh-mục-migration-scripts-flyway-versioned-scripts) áp dụng vào database được chỉ định. `V11` có lệnh xóa và tạo lại bảng Quartz, nên cần kiểm tra dữ liệu scheduler và kế hoạch sao lưu trước khi áp dụng lên DB đã có Quartz.

## Build và kiểm tra Identity

```powershell
mvn -pl projects/identity-service -am -DskipTests package
java -jar projects/identity-service/target/identity-service-0.0.1.jar
```

Khi thiếu cặp `JWT_PRIVATE_KEY`/`JWT_PUBLIC_KEY`, Identity tạo khóa phát triển tạm lúc khởi động. Token đã cấp sẽ mất hiệu lực khi service khởi động lại. Đặt cả hai biến nếu cần giữ khóa ổn định giữa các lần chạy.

Trong PowerShell thứ hai, kiểm tra JWKS và đăng ký bằng dữ liệu thử. Lệnh đăng ký tạo bản ghi trong DB local. Đổi số điện thoại trước khi chạy lại.

```powershell
$identity = 'http://localhost:8084'
(Invoke-RestMethod "$identity/.well-known/jwks.json").keys | Select-Object kid, alg

$request = @{
    phoneNumber = '0900000001'
    fullName = 'Khách Hàng Kiểm Thử'
    password = 'local-test-password'
} | ConvertTo-Json
$session = Invoke-RestMethod -Method Post -Uri "$identity/api/v1/auth/register" `
    -ContentType 'application/json' -Body $request
Invoke-RestMethod "$identity/api/v1/auth/me" -Headers @{
    Authorization = "Bearer $($session.data.access_token)"
}
```

Có thể dùng [Postman collection](../postman/postman/collections/identity-service/) với môi trường [Local](../postman/postman/environments/Local.environment.yaml). `baseUrl` mặc định là `http://localhost:8084`. API gửi OTP trả kết quả tiếp nhận. Hộp thư/SMS cần pipeline chuyển phát, hiện là [hạng mục chưa hoàn thiện](../00-overview/implementation-status.md#các-hạng-mục-còn-thiếu-theo-mức-ưu-tiên).

## Cấu hình khi chạy thêm module

Workspace có các tệp Compose riêng cho [PostgreSQL](../docker/db/postgres/docker-compose.yaml), [Redis Stack](../docker/rateLimiter/docker-compose.yaml) và [Kafka](../docker/kafka/docker-compose.yaml). Nếu dùng Redis Stack qua Compose, rà soát đường dẫn mount cấu hình và đồng bộ xác thực giữa server và healthcheck. Image Redis Stack đọc tệp cấu hình mount tại `/redis-stack.conf`. [Hướng dẫn cấu hình Redis Stack](https://redis.io/docs/latest/operate/oss_and_stack/install/archive/install-stack/docker/#config-files)

| Thành phần | Cấu hình trong workspace |
|---|---|
| Gateway | `GATEWAY_PORT` mặc định `8080`, `IDENTITY_SERVICE_URL` mặc định `http://localhost:8084`, `API_SERVICE_URL` mặc định `http://localhost:8081`. Đặt `REDIS_HOST`, `REDIS_PORT` và `REDIS_PASSWORD` cho Redis local. |
| API | `PORT` mặc định `8081`. Dùng bộ biến `DB_*` và `JWT_JWKS_URI`, mặc định trỏ đến Identity local. |
| Saga | `server.port` là `8082`. Datasource lấy tên DB từ `SAGA_DB_NAME`, mặc định `commerceflow_orchestrator_db`. |
| Event consumer | `server.port` trong YAML là `8081`, trùng API nếu mở HTTP cùng lúc. Có thể cấu hình `SERVER_PORT` khi cần. Datasource lấy tên DB từ `CONSUMER_DB_NAME`, mặc định `commerceflow_inventory_db`. |
| Job | `server.port` trong YAML là `8083`. Dùng bộ biến `DB_*` và `REDIS_*`. Quartz JDBC yêu cầu các bảng từ `V11`. |
| Kafka | Compose khai báo ba broker và Kafka UI trên host port `8080`, trùng gateway. Khi chạy local, chỉnh external advertised listeners về địa chỉ mà client truy cập được. Identity smoke test không cần Kafka. |

Chạy test Maven với `mvn -B -ntp test`. Xem [chiến lược kiểm thử](../14-testing/test-strategy.md) để biết các kịch bản tích hợp và kiểm thử tải.
