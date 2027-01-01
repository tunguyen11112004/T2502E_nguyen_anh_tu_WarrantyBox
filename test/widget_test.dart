import 'package:flutter_test/flutter_test.dart';
import 'package:warranty_box/data/services/ocr_service.dart';
import 'package:warranty_box/domain/models/ocr_draft.dart';
import 'package:warranty_box/domain/models/product.dart';

void main() {
  group('ReceiptParser OCR extraction', () {
    test('extracts standard Vietnamese invoice accurately', () {
      const sample = '''
HÓA ĐƠN MUA HÀNG
Điện máy X
Sản phẩm: MacBook Pro (M3)
Số seri: C02YM4K8MD6R
Ngày mua: 20/03/2026
Bảo hành: 12 tháng
''';
      final draft = ReceiptParser.parse(
        rawText: sample,
        capturedImages: const [],
        now: DateTime(2026, 4, 1),
      );

      expect(draft.isBlurryOrUnreadable, isFalse);
      expect(draft.productName, 'MacBook Pro (M3)');
      expect(draft.nameConfidence, FieldConfidence.high);
      expect(draft.category, 'Laptop & PC');
      expect(draft.serialNumber, 'C02YM4K8MD6R');
      expect(draft.serialConfidence, FieldConfidence.high);
      expect(draft.purchaseDate, DateTime(2026, 3, 20));
      expect(draft.warrantyMonths, 12);
      expect(draft.isWarrantyEstimated, isFalse);
      expect(draft.seller, 'Điện máy X');
    });

    test('flags blurry or too-short text properly', () {
      final draft = ReceiptParser.parse(
        rawText: 'HĐ mờ 123',
        capturedImages: const [],
      );

      expect(draft.isBlurryOrUnreadable, isTrue);
      expect(draft.warnings, isNotEmpty);
    });

    test('detects invalid calendar date (e.g. 31/02/2026)', () {
      const sample = '''
HÓA ĐƠN MUA HÀNG
CellphoneS
Sản phẩm: Tai nghe Sony WH-1000XM5
Ngày mua: 31/02/2026
Bảo hành: 12 tháng
''';
      final draft = ReceiptParser.parse(
        rawText: sample,
        capturedImages: const [],
        now: DateTime(2026, 4, 1),
      );

      expect(draft.purchaseDate, isNull);
      expect(draft.purchaseDateConfidence, FieldConfidence.low);
      expect(
        draft.warnings.any((w) => w.contains('không tồn tại trên lịch')),
        isTrue,
      );
    });

    test('marks warranty duration as estimated when missing from receipt', () {
      const sample = '''
HÓA ĐƠN BÁN LẺ
FPT Shop
Sản phẩm: iPhone 16 Pro
Ngày mua: 10/03/2026
''';
      final draft = ReceiptParser.parse(
        rawText: sample,
        capturedImages: const [],
        now: DateTime(2026, 4, 1),
      );

      expect(draft.isWarrantyEstimated, isTrue);
      expect(draft.warrantyMonths, 12);
      expect(draft.warrantyMonthsConfidence, FieldConfidence.low);
    });
  });

  group('Product warranty calculations', () {
    test('calculates end date safely across leap years and month lengths', () {
      final end = Product.calculateEndDate(DateTime(2024, 2, 29), 12);
      expect(end, DateTime(2025, 2, 28));
    });

    test('classifies active, expiringSoon, and expired accurately', () {
      final refNow = DateTime(2026, 5, 1);

      final active = Product(
        id: '1',
        name: 'MacBook',
        category: 'Laptop & PC',
        purchaseDate: DateTime(2026, 1, 1),
        warrantyMonths: 12,
        warrantyEndDate: DateTime(2027, 1, 1),
        serialNumber: 'ABC12345',
        seller: 'Điện máy X',
        createdAt: refNow,
      );
      expect(active.statusAt(refNow), WarrantyStatus.active);

      final expiring = active.copyWith(
        warrantyEndDate: DateTime(2026, 5, 10),
      );
      expect(expiring.statusAt(refNow), WarrantyStatus.expiringSoon);

      final expired = active.copyWith(
        warrantyEndDate: DateTime(2026, 4, 20),
      );
      expect(expired.statusAt(refNow), WarrantyStatus.expired);
    });
  });
}
