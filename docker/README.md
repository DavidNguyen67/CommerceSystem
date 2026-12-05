# Docker Compose cho 7 VPS CommerceSystem

Mỗi VPS chạy một project Compose trên Linux. IP dưới đây là ví dụ cho mạng private hoặc VPN. Thay bằng địa chỉ thực trước khi khởi động.

| VPS | Tài nguyên theo sơ đồ | Thư mục | Dịch vụ và IP mẫu |
| --- | --- | --- | --- |
| 1 | 1 vCPU · 1 GB RAM · 20 GB | [vps1-gateway](vps1-gateway/compose.yaml) | Gateway + Redis rate limiter · 10.0.0.11 |
| 2 | 1 vCPU · 2 GB RAM · 25 GB | [vps2-app](vps2-app/compose.yaml) | API + Identity · 10.0.0.12 |
| 3 | 2 vCPU · 4 GB RAM · 30 GB | [vps3-workers](vps3-workers/compose.yaml) | Saga Orchestrator + Event Consumer + Job · 10.0.0.13 |
| 4 | 2 vCPU · 4 GB RAM · 30 GB | [vps4-database](vps4-database/compose.yaml) | PostgreSQL + MongoDB + Redis Cluster · 10.0.0.5 |
| 5 | 1 vCPU · 2 GB RAM · 25 GB | [vps5-7-kafka](vps5-7-kafka/compose.yaml) | Kafka broker/controller 1 · 10.0.0.15 |
| 6 | 1 vCPU · 2 GB RAM · 25 GB | [vps5-7-kafka](vps5-7-kafka/compose.yaml) | Kafka broker/controller 2 · 10.0.0.16 |
| 7 | 1 vCPU · 2 GB RAM · 25 GB | [vps5-7-kafka](vps5-7-kafka/compose.yaml) | Kafka broker/controller 3 · 10.0.0.17 |

### Script cài Docker trên Ubuntu 24.04

Nếu bản đã chép lên VPS báo lỗi `cannot execute: required file not found`, chuyển dấu xuống dòng Windows sang LF ngay trên VPS rồi chạy lại.

```sh
sed -i 's/\r$//' install_docker.sh
chmod +x install_docker.sh
./install_docker.sh
```

## Chuẩn bị mạng và biến môi trường

Cài Docker Engine và Compose plugin trên VPS. Workspace hiện có bảy file môi trường đã điền mật khẩu và khóa. Trên VPS 1–4, chép file **.env** từ thư mục Compose tương ứng. Trên VPS 5–7, chép đúng file **.env.vps5**, **.env.vps6** hoặc **.env.vps7** và đặt tên đích là **.env**. Đặt quyền bằng lệnh `chmod 600 .env` trên từng VPS. Các file này thuộc danh sách Git bỏ qua, nên hãy chuyển riêng cùng bộ triển khai.

| Giá trị đã tạo | Nơi sử dụng |
| --- | --- |
| `REDIS_PASSWORD` cho rate limiter | VPS 1 dùng mật khẩu riêng |
| `DB_PASSWORD` và `REDIS_PASSWORD` cho Redis Cluster | Cùng giá trị tương ứng trên VPS 2–4 |
| `POSTGRES_PASSWORD`, `MONGO_ROOT_PASSWORD`, `MONGO_APP_PASSWORD` | VPS 4 dùng ba mật khẩu riêng |
| `JWT_PRIVATE_KEY`, `JWT_PUBLIC_KEY`, `JWT_KEY_ID` | VPS 2 dùng cặp khóa RSA 2048 bit. Mã khóa lấy từ dấu vân tay SHA-256 của khóa công khai |
| `KAFKA_CLUSTER_ID` | VPS 5–7 dùng chung một ID. Node ID vẫn lần lượt là 1, 2 và 3 |

Mỗi mật khẩu được sinh từ 32 byte ngẫu nhiên và lưu dưới dạng 64 ký tự hex. Khi cần sinh mật khẩu mới, dùng `openssl rand -hex 32`. Nếu PostgreSQL hoặc MongoDB đã có volume được khởi tạo, đổi mật khẩu tài khoản trong database rồi đồng bộ lại các file môi trường tương ứng.

Trước khi chạy, thay các IP private/VPN mẫu trong `APP_BIND_IP`, `API_SERVICE_URL`, `IDENTITY_SERVICE_URL`, `DB_BIND_IP`, `DB_HOST`, `KAFKA_BIND_IP`, `KAFKA_CONTROLLER_QUORUM_VOTERS` và `KAFKA_BOOTSTRAP_SERVERS`. Giữ `GATEWAY_BIND_IP=127.0.0.1` nếu reverse proxy cùng VPS 1. Điền domain thực vào `JWT_ISSUER` và cập nhật các biến `*_IMAGE` theo registry hoặc image đã build.

| Đích | Cổng TCP | Nguồn được phép |
| --- | --- | --- |
| VPS 1 | 443, và 80 nếu dùng HTTP challenge hoặc redirect | Internet khi đã có reverse proxy TLS |
| VPS 2 | 8081, 8084 | VPS 1. API gọi JWKS qua mạng container cùng máy |
| VPS 4 | 5432, 7001–7003 | VPS 2 và VPS 3 |
| VPS 4 | 27017 | Chỉ các máy chạy ứng dụng cần MongoDB |
| VPS 4 | 17001–17003 | Nội bộ VPS 4 cho Redis cluster bus |
| VPS 5–7 | 9092 | VPS 3 và ba VPS Kafka |
| VPS 5–7 | 9093 | Chỉ ba VPS Kafka |

Áp dụng allowlist ở firewall nhà cung cấp hoặc firewall lọc được cổng Docker publish. Gateway bind mặc định **127.0.0.1:8080** để reverse proxy trên VPS 1 chuyển tiếp vào. Nếu reverse proxy nằm trên máy khác, đặt **GATEWAY_BIND_IP** thành IP private của VPS 1 và chỉ cấp quyền truy cập cổng 8080 cho máy proxy. PostgreSQL, MongoDB, Redis và Kafka dùng kết nối private/VPN trong cấu hình này.

Giữ **DB_USERNAME**, **DB_PASSWORD** và mật khẩu Redis dữ liệu giống nhau giữa VPS 2, 3 và 4. **DB_NAME** trên VPS 2–3 khớp **POSTGRES_DB** trên VPS 4. Redis rate limiter trên VPS 1 dùng mật khẩu riêng. **BLOOM_FILTER_CAPACITY** phải giống nhau trên VPS 2 và VPS 3. Mặc định dành chỗ cho 1 triệu mục mỗi bộ lọc.

### Cặp khóa JWT trên VPS 2

File **.env** của VPS 2 đã chứa khóa riêng PKCS#8 và khóa công khai X.509, mỗi khóa được mã hóa Base64 trên một dòng. **JWT_ISSUER** là URL mà Identity công bố trong JWT. Đặt theo domain thật của Gateway hoặc Identity. Nếu cần tạo cặp khóa mới, chạy lệnh sau trên máy tin cậy.

```sh
umask 077
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out identity.key
openssl pkcs8 -topk8 -nocrypt -in identity.key -outform DER | openssl base64 -A > jwt-private.b64
openssl pkey -in identity.key -pubout -outform DER | openssl base64 -A > jwt-public.b64
```

Đặt nội dung **jwt-private.b64** vào **JWT_PRIVATE_KEY**, **jwt-public.b64** vào **JWT_PUBLIC_KEY** và chọn **JWT_KEY_ID** mới tương ứng với cặp khóa.

### Image cho các service Java

Nếu đã có image trong registry, điền đúng tên và tag trong file môi trường và đăng nhập registry trên VPS cần pull. Nếu tự build, dùng máy build có checkout đầy đủ, gồm thư mục **projects/**. Chạy từ thư mục gốc CommerceSystem, thay **registry.example.com/commerce** bằng namespace của bạn và điền đúng các tag đã push vào file môi trường.

```sh
REGISTRY=registry.example.com/commerce
for service in gateway-service api-service identity-service saga-orchestrator event-consumer job-service; do
  docker build --build-arg SERVICE="$service" -f docker/Dockerfile -t "$REGISTRY/$service:0.0.1" . || exit 1
  docker push "$REGISTRY/$service:0.0.1" || exit 1
done
```

## Thứ tự khởi động

Chạy lệnh trong thư mục Compose của VPS tương ứng. Dùng **docker compose config -q** để kiểm tra sau khi điền mỗi file môi trường.

### 1. VPS 4 — Dữ liệu

Triển khai thư mục **docker/vps4-database/** và giữ các migration tại **projects/common-model/src/main/resources/db/migration/** theo cấu trúc repo. PostgreSQL tạo role ứng dụng và ba database trong lần khởi tạo volume mới. Flyway dùng các migration có sẵn của ứng dụng, gồm bảng Quartz. Mỗi database chỉ chạy một tiến trình migration tại một thời điểm.

```sh
docker compose --profile migrate config -q
docker compose up -d --wait postgres mongo redis-7001 redis-7002 redis-7003
docker compose run --rm --no-deps redis-init &&
docker compose run --rm --no-deps migrate-main &&
docker compose run --rm --no-deps migrate-saga &&
docker compose run --rm --no-deps migrate-consumer
```

Với volume PostgreSQL đã có dữ liệu, script khởi tạo role và database chỉ chạy tự động trên volume mới. Kiểm tra role, quyền, lịch sử Flyway và sao lưu trước khi áp migration lên database đang sử dụng. Migration V11 có lệnh xóa và tạo lại bảng Quartz. Nếu các database đã có bảng nhưng thiếu lịch sử Flyway, kiểm tra trạng thái migration trước khi áp dụng.

MongoDB chạy standalone. Redis Cluster có ba master cùng VPS 4, bao phủ 16.384 hash slots và hỗ trợ lệnh Bloom Filter cho Identity/Job. Mất VPS 4 làm gián đoạn cả ba hệ dữ liệu. Sao lưu các volume dữ liệu ra máy khác.

Identity dùng tiền tố Redis **{identity-otp}:** để mã OTP và bộ đếm của Lua script nằm cùng hash slot. Nếu chuyển từ cấu hình Redis cũ, các OTP đang chờ cần được gửi lại sau khi chuyển sang tiền tố mới.

### 2. VPS 5–7 — Kafka KRaft

Ba file Kafka đã dùng cùng một cluster ID mới. Dùng lệnh dưới đây nếu cần sinh ID cho một cụm Kafka mới khác.

```sh
docker run --rm --entrypoint /opt/kafka/bin/kafka-storage.sh \
  apache/kafka:4.3.2 random-uuid
```

Giữ nguyên **KAFKA_CLUSTER_ID** sau khi Kafka đã ghi metadata vào volume. Cả ba file môi trường phải khai báo cùng danh sách **KAFKA_CONTROLLER_QUORUM_VOTERS**. Mỗi **KAFKA_BIND_IP** là địa chỉ của đúng VPS. Khởi động cả ba rồi kiểm tra từ một broker.

```sh
docker compose up -d
docker compose ps
docker compose exec -T kafka /opt/kafka/bin/kafka-metadata-quorum.sh \
  --bootstrap-server 127.0.0.1:9092 describe --status
docker compose exec -T kafka /opt/kafka/bin/kafka-topics.sh \
  --bootstrap-server 127.0.0.1:9092 --list
```

Topic mặc định có hệ số replication 3 và tối thiểu 2 replica đồng bộ. Broker tắt tự tạo topic. Khi có tên topic thực tế của ứng dụng, tạo topic theo lệnh sau và thay **TEN_TOPIC**. Kiểm tra quota đĩa theo tải. Mức 256 MiB được tính **trên từng partition**, còn thời gian mặc định là 24 giờ.

```sh
docker compose exec -T kafka /opt/kafka/bin/kafka-topics.sh \
  --bootstrap-server 127.0.0.1:9092 --create --if-not-exists \
  --topic TEN_TOPIC --partitions 3 --replication-factor 3
```

### 3. VPS 2, VPS 3 rồi VPS 1 — Ứng dụng

Trên mỗi VPS, pull image và khởi động sau khi migration và các kiểm tra hạ tầng đã thành công. Nếu dùng image build sẵn trên chính máy, có thể bỏ lệnh pull.

```sh
docker compose config -q
docker compose pull
docker compose up -d
docker compose ps
docker compose logs --tail=80
```

Từ VPS 1, kiểm tra trực tiếp Identity qua IP private của VPS 2, rồi kiểm tra cùng đường dẫn qua Gateway. Thay IP mẫu nếu cần.

```sh
curl -fsS http://10.0.0.12:8084/.well-known/jwks.json
curl -fsS http://127.0.0.1:8080/.well-known/jwks.json
```

API dùng JWKS qua địa chỉ Docker nội bộ trên VPS 2. Kafka bootstrap được truyền cho nhóm worker. Các service hiện chưa có cấu hình kết nối MongoDB trong mã nguồn, nên MongoDB được khởi tạo để dùng khi có service cần kết nối. Redis rate limiter trên VPS 1 lưu bộ đếm trong RAM, bộ đếm khởi tạo lại sau khi Redis restart.
