# WarrantyBox — Ví bảo hành điện tử (Flutter / Dart)

Ứng dụng di động **Camera-first** giúp người dùng chụp hóa đơn, phiếu bảo hành hoặc tem số seri; tự động trích xuất thông tin bằng **Google ML Kit OCR**, lưu trữ cục bộ bằng **SQLite**, nhắc hạn bảo hành tự động và xuất hồ sơ yêu cầu bảo hành nhanh chóng.

---

## 1. Tính năng đã triển khai (MVP hoàn chỉnh)

- **01 Dashboard**: Tổng quan thiết bị đang bảo hành, cảnh báo thiết bị sắp hết hạn (≤ 30 ngày), nút quét nhanh Camera-first và danh sách thiết bị gần đây.
- **02 Camera quét**:
  - Mở Camera trực tiếp với khung căn chỉnh hóa đơn/phiếu bảo hành, bật/tắt flash.
  - Hỗ trợ **chụp nhiều trang** (Hóa đơn, Phiếu bảo hành, Tem số seri) hoặc chọn ảnh từ thư viện.
  - Xử lý trường hợp **quyền Camera bị từ chối** (mở Cài đặt + fallback chọn thư viện).
  - Tích hợp **Hóa đơn mẫu (Demo)** và **Giả lập ảnh mờ** ngay trên thanh công cụ để dễ nghiệm thu trên Android Emulator.
- **03 Xác nhận OCR**:
  - Tự động điền sẵn Tên sản phẩm, Phân loại, Ngày mua, Thời hạn bảo hành, Số seri, Cửa hàng kèm **nhãn độ tin cậy (Confidence Badge)**.
  - Chạm ảnh chứng từ gốc để phóng to đối chiếu trực tiếp.
  - Kiểm tra **ngày không hợp lệ** (vd: `31/02`, ngày tương lai), **ảnh mờ / ít chữ**, và **bắt buộc người dùng xác nhận** nếu thời hạn bảo hành do hệ thống suy đoán.
- **04 Danh sách thiết bị**: Tìm kiếm theo tên / số seri / cửa hàng, lọc theo trạng thái bảo hành và phân loại.
- **05 Chi tiết bảo hành**: Thanh tiến độ thời hạn, sao chép số seri 1 chạm, sửa ghi chú, thư viện chứng từ gốc (+ thêm ảnh mới), nút thử gửi thông báo nhắc hạn ngay.
- **06 Yêu cầu bảo hành**: Chọn thiết bị, chọn/nhập mô tả lỗi nhanh, đính kèm ảnh hiện trạng lỗi, xác nhận xuất hồ sơ (không tự động gửi khi chưa được đồng ý), sao chép/chia sẻ hồ sơ cho CSKH và lưu lịch sử.

---

## 2. Công nghệ sử dụng

- **Flutter & Dart** (Material 3)
- **Quản lý trạng thái**: `flutter_riverpod`
- **Camera & Ảnh**: `camera`, `image_picker`, `permission_handler`
- **OCR On-device (Offline, miễn phí)**: `google_mlkit_text_recognition`
- **Lưu trữ cục bộ**: `sqflite` (SQLite với 3 bảng `products`, `documents`, `claims` + dữ liệu demo sẵn)
- **Thông báo nhắc hạn**: `flutter_local_notifications`, `timezone`
- **Xuất & chia sẻ hồ sơ**: `share_plus`

---

## 3. Hướng dẫn mở và chạy bằng Android Studio

1. Mở **Android Studio** -> chọn **File > Open** -> trỏ tới thư mục `WarrantyBox`.
2. Đợi Android Studio đồng bộ dự án, hoặc mở tab **Terminal** trong Android Studio và chạy:
   ```bash
   flutter pub get
   ```
3. Mở **Device Manager** trong Android Studio, khởi động một **Android Emulator** (khuyến nghị API 33 / Android 13 trở lên) hoặc cắm điện thoại Android đã bật *USB Debugging*.
4. Chọn cấu hình chạy `main.dart` trên thanh công cụ Android Studio và nhấn nút **Run (▶)** (hoặc `Shift + F10`).

---

## 4. Kịch bản Demo nghiệm thu nhanh

1. **Mở ứng dụng**: Xem 6 thiết bị mẫu trên **Dashboard** (`MacBook Pro 14" (M3)`, `Tai nghe Sony WH-1000XM5` còn 4 ngày hết hạn, `Máy pha cà phê Breville`, ...).
2. **Thử luồng Camera → OCR → Xác nhận → Lưu**:
   - Bấm nút **Quét hóa đơn** nổi bật ở góc dưới.
   - Trên điện thoại thật: chụp hóa đơn/phiếu bảo hành rồi bấm **Quét**.
   - Trên Android Emulator: bấm biểu tượng **Hóa đơn mẫu** (góc dưới phải) hoặc biểu tượng **✨** (góc trên phải) để thử cả 2 kịch bản *Hóa đơn chuẩn* và *Ảnh mờ*.
   - Kiểm tra các trường có nhãn độ tin cậy -> bấm **Xác nhận & Lưu hồ sơ** -> xem thẳng màn **Chi tiết bảo hành**.
3. **Thử nhắc hạn bảo hành**:
   - Ở Dashboard bấm biểu tượng **Chuông 🔔** (hoặc ở màn Chi tiết thiết bị bấm biểu tượng **Chuông** trên góc phải) -> chọn **Thử nhắc** để nhận thông báo cục bộ ngay lập tức.
4. **Thử Tìm kiếm & Lọc**: Chuyển sang tab **Thiết bị**, thử tìm `"Sony"` hoặc lọc theo `"Sắp hết hạn"`.
5. **Thử Yêu cầu bảo hành**: Mở chi tiết 1 thiết bị -> bấm **Yêu cầu bảo hành** -> chọn mô tả lỗi -> tích xác nhận -> bấm **Xuất hồ sơ yêu cầu bảo hành** để xem, sao chép hoặc chia sẻ hồ sơ.

---

## 5. Kiểm thử tự động

Chạy kiểm tra phân tích tĩnh và unit test trong Terminal của Android Studio:

```bash
flutter analyze
flutter test
```
