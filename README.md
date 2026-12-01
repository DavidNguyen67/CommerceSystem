# CommerceFlow

CommerceFlow là dự án sàn thương mại điện tử đa người bán theo kiến trúc hướng sự kiện. Workspace hiện có tám Maven module. Identity đã có REST API xác thực, còn các luồng catalog, checkout, tồn kho, thanh toán và Saga đang ở mức thiết kế hoặc nền tảng mã nguồn.

- [Chạy Identity trên máy phát triển](16-deployment/local-development.md)
- [API Identity và đặc tả API marketplace](06-api/api-specifications.md)
- [Hiện trạng tám module và các phần còn thiếu](00-overview/implementation-status.md)
- [Bản đồ toàn bộ tài liệu](00-overview/README.md)

## Workspace

`pom.xml` ở thư mục gốc tổng hợp tám module. Mỗi module có POM riêng. Hiện `projects/` bị Git bỏ qua, vì vậy cần có đủ mã nguồn trong workspace trước khi build.

| Module trong `projects/` | Vai trò hiện tại | Cổng trong cấu hình |
|---|---|---|
| `common-core` | Tiện ích, kiểu phản hồi và adapter DB/Redis/Kafka dùng chung | |
| `common-model` | Entity, enum, hợp đồng xác thực và Flyway `V1`–`V11` | |
| `gateway-service` | Định tuyến HTTP, chuyển tiếp header và Redis rate limiting | `8080` |
| `identity-service` | Đăng ký, đăng nhập, refresh, logout, thông tin phiên, JWKS và OTP | `8084` |
| `api-service` | Cấu hình OAuth2 Resource Server và xử lý lỗi REST | `8081` |
| `saga-orchestrator` | Bootstrap và repository lưu trạng thái Saga | `8082` |
| `event-consumer` | Bootstrap và repository tồn kho/vận chuyển | `8081` |
| `job-service` | Quartz JDBC, nạp lại Bloom filter và dọn customer outbox | `8083` |

Các cổng trong bảng lấy từ `application.yaml`. Xem [cấu hình local](16-deployment/local-development.md#cấu-hình-khi-chạy-thêm-module) khi chạy nhiều module và Kafka UI cùng lúc.

## Thiết kế hệ thống

| Chủ đề | Tài liệu |
|---|---|
| Nghiệp vụ, yêu cầu và phạm vi | [BRD](01-business/BRD.md), [SRS](02-requirements/SRS.md) |
| Kiến trúc và giao dịch phân tán | [Kiến trúc hệ thống](03-architecture/system-architecture.md), [thiết kế Saga](03-architecture/saga-design.md), [sơ đồ luồng](08-sequence/sequence-diagrams.md) |
| Kafka và hợp đồng sự kiện | [Kiến trúc Kafka](05-kafka/kafka-architecture.md), [hợp đồng sự kiện](05-kafka/event-contracts.md) |
| Dữ liệu và migration | [ERD và quy trình Flyway](07-database/erd-and-data-models.md), [từ điển dữ liệu](07-database/data-dictionary.md) |
| Vận hành và chất lượng | [Kiến trúc triển khai](16-deployment/deployment-architecture.md), [chiến lược kiểm thử](14-testing/test-strategy.md), [kế hoạch benchmark](15-performance/performance-benchmark-plan.md) |
