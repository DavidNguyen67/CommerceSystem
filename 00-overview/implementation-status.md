# Hiện trạng triển khai CommerceFlow

Phạm vi rà soát ngày 01/12/2026 gồm tám Maven module trong workspace, cấu hình chạy, Flyway, SQL tham khảo, Docker Compose, Postman và bộ đặc tả. Các mục tiêu nghiệp vụ và kiến trúc được mô tả trong [bản đồ tài liệu](README.md).

## Tiến độ theo module

| Module | Có trong mã nguồn | Phần còn thiếu |
|---|---|---|
| `common-core` | `ApiResponse`, UUIDv7, OTP, tiện ích và cấu hình dùng chung cho DB, Redis, RedisBloom, Kafka | Kiểm thử tích hợp các adapter với hạ tầng thật |
| `common-model` | Entity, enum, hợp đồng xác thực và Flyway `V1`–`V11` | Chuẩn hóa quyền sở hữu schema giữa các service và hợp đồng sự kiện có phiên bản |
| `gateway-service` | Route Identity/API và Redis rate limiter | Xác minh định danh dùng làm rate-limit key và kiểm thử tuyến qua gateway |
| `identity-service` | Đăng ký, đăng nhập, refresh, logout, `/me`, JWKS, tạo và xác nhận OTP qua Redis và outbox | Chuyển yêu cầu từ outbox đến nhà cung cấp email/SMS, hoàn thiện kiểm soát role, OTP và thu hồi phiên |
| `api-service` | OAuth2 Resource Server, chuyển claims thành principal, xử lý lỗi REST | Controller và nghiệp vụ catalog, giỏ hàng, checkout, webhook và các API marketplace trong đặc tả |
| `saga-orchestrator` | Bootstrap và repository cho saga/step | State machine, consumer, lệnh bù trừ và cơ chế phục hồi saga |
| `event-consumer` | Bootstrap và repository cho tồn kho, vận chuyển | Kafka listener, chống xử lý trùng, nghiệp vụ tồn kho/vận chuyển và worker thông báo |
| `job-service` | Quartz JDBC, job nạp lại Bloom filter và dọn `customer_outbox` | Đồng bộ vòng đời outbox với job dọn dẹp, thêm job hết hạn đơn, đối soát thanh toán, escrow và phục hồi saga |

## Các hạng mục còn thiếu theo mức ưu tiên

| Ưu tiên | Hạng mục | Điều kiện hoàn thành |
|---|---|---|
| P0 | Build tái lập từ Git. Rule `projects` ở `.gitignore` loại toàn bộ tám module khỏi repo hiện tại | Nguồn của cả tám module được quản lý phiên bản hoặc có cách lấy nguồn rõ ràng. Một bản clone sạch có thể chạy build và test trong CI |
| P0 | Cấu hình và bảo mật Identity. Có giá trị thông tin kết nối mặc định trong mã/cấu hình. Còn thiếu kiểm soát role do client gửi, ràng buộc tài khoản cho OTP và cơ chế thu hồi phiên thực sự. Cần bỏ log token thô | Cấu hình local tách khỏi secrets triển khai. Thông tin đã lộ được rà soát và xoay vòng nếu đang dùng. Test bao phủ chính sách role, quyền cập nhật liên hệ và vòng đời phiên |
| P1 | Hoàn thiện chuyển phát OTP. Identity mới ghi `customer_outbox`. Checkout tương tự còn thiếu đường phát từ dữ liệu nghiệp vụ đến consumer | Chọn và cấu hình cơ chế phát outbox, Kafka topic và consumer. Kiểm thử từ API đến hộp thư/SMS thử nghiệm, bao gồm hết hạn, retry, chống gửi trùng và dọn bản ghi |
| P1 | Chuẩn hóa migration và cấu hình local. Các bản SQL tham khảo đã lệch Flyway. Cấu hình DB hiện có cả tên dùng chung và riêng theo module | Một quy trình bootstrap dùng Flyway cho DB mới. Có smoke test xác nhận schema hợp lệ và tài liệu quyền sở hữu dữ liệu khớp cấu hình |
| P1 | Hoàn thiện luồng mua hàng đầu tiên | Có luồng catalog → checkout → giữ tồn → thanh toán → xác nhận hoặc bù trừ đi xuyên API, Kafka và saga. Có test idempotency, đặt hàng đồng thời và webhook đến muộn |
| P2 | Tài liệu và vận hành sau khi có luồng chạy | Có OpenAPI đọc được bằng máy cho API hiện hành, mapping FR/BR → API/event → test, cấu hình telemetry/alert, runbook retry/DLQ và kết quả benchmark đo được |

## Bằng chứng kiểm thử và hạ tầng

- Mã nguồn có unit test cho DB/Redis helper, chuyển JWT claims, xử lý lỗi API và nhánh xác nhận OTP. `common-model` có sanity test. Gateway, saga và consumer có test nạp Spring context. Ma trận [chiến lược kiểm thử](../14-testing/test-strategy.md) mô tả các kịch bản tích hợp cần thực hiện.
- Có ba tệp Compose cho PostgreSQL, Redis Stack và Kafka. Chưa thấy cấu hình triển khai Kafka Connect/Debezium, mail worker, cụm ứng dụng hoặc pipeline CI trong workspace đã rà soát. Xem [hướng dẫn local](../16-deployment/local-development.md) và [kiến trúc triển khai mục tiêu](../16-deployment/deployment-architecture.md).
