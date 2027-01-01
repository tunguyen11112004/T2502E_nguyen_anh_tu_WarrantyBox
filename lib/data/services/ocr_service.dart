import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../domain/models/document.dart';
import '../../domain/models/ocr_draft.dart';
import '../../domain/models/product.dart';

/// Pure receipt/warranty card text parser — easily unit-testable without platform channels.
class ReceiptParser {
  static final List<String> _knownStores = [
    'Điện máy Xanh',
    'Điện máy X',
    'Thế Giới Di Động',
    'CellphoneS',
    'FPT Shop',
    'Nguyễn Kim',
    'MediaMart',
    'Phong Vũ',
    'GearVN',
    'Hoàng Hà Mobile',
    'ShopDunk',
    'TopZone',
    'Viettel Store',
    'Di Động Việt',
    'Meta.vn',
    'Tiki',
    'Shopee Mall',
  ];

  static OcrDraft parse({
    required String rawText,
    required List<CapturedImageItem> capturedImages,
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final cleaned = rawText.trim();
    final warnings = <String>[];

    if (cleaned.length < 18) {
      return OcrDraft(
        rawText: cleaned,
        capturedImages: capturedImages,
        isBlurryOrUnreadable: true,
        warnings: const [
          'Ảnh có thể bị mờ, thiếu sáng hoặc chứa quá ít chữ. Vui lòng chụp lại rõ nét hơn hoặc nhập nhanh thủ công.',
        ],
      );
    }

    final lines = cleaned
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    // 1. Product Name
    final nameResult = _extractProductName(lines);
    final category = _inferCategory(nameResult.$1);

    // 2. Serial Number
    final serialResult = _extractSerial(lines);

    // 3. Purchase Date
    final dateResult = _extractPurchaseDate(cleaned, referenceNow);
    if (dateResult.$3 != null) {
      warnings.add(dateResult.$3!);
    }

    // 4. Warranty Months
    final warrantyResult = _extractWarrantyMonths(cleaned);
    if (warrantyResult.$3) {
      warnings.add(
        'Không tìm thấy thời hạn bảo hành rõ ràng trên chứng từ. Vui lòng chọn và xác nhận thời hạn trước khi lưu.',
      );
    }

    // 5. Seller / Store
    final sellerResult = _extractSeller(lines, cleaned);

    if (serialResult.$2 == FieldConfidence.missing) {
      warnings.add(
        'Chưa nhận diện được số seri (S/N). Bạn có thể bổ sung hoặc chụp thêm tem thiết bị.',
      );
    }

    final missingCount = [
      nameResult.$2,
      dateResult.$2,
      warrantyResult.$2,
      serialResult.$2,
    ].where((c) => c == FieldConfidence.missing).length;

    final blurry = missingCount >= 3 && lines.length < 4;
    if (blurry) {
      warnings.insert(
        0,
        'Độ rõ nét thấp: chỉ trích xuất được rất ít thông tin. Hãy kiểm tra lại ảnh gốc.',
      );
    }

    return OcrDraft(
      rawText: cleaned,
      capturedImages: capturedImages,
      productName: nameResult.$1,
      nameConfidence: nameResult.$2,
      category: category,
      purchaseDate: dateResult.$1,
      purchaseDateConfidence: dateResult.$2,
      warrantyMonths: warrantyResult.$1,
      warrantyMonthsConfidence: warrantyResult.$2,
      isWarrantyEstimated: warrantyResult.$3,
      serialNumber: serialResult.$1,
      serialConfidence: serialResult.$2,
      seller: sellerResult.$1,
      sellerConfidence: sellerResult.$2,
      isBlurryOrUnreadable: blurry,
      warnings: warnings,
    );
  }

  static (String, FieldConfidence) _extractProductName(List<String> lines) {
    final labelRegex = RegExp(
      r'^(?:sản phẩm|san pham|tên sản phẩm|ten san pham|thiết bị|thiet bi|model|mã hàng|product|item)\s*[:\-]\s*(.+)$',
      caseSensitive: false,
    );
    for (final line in lines) {
      final m = labelRegex.firstMatch(line);
      if (m != null) {
        final value = m.group(1)!.trim();
        if (value.length >= 2) {
          return (value, FieldConfidence.high);
        }
      }
    }

    // Fallback: look for common brand keywords
    final brandRegex = RegExp(
      r'(MacBook|iPhone|iPad|AirPods|Samsung|Galaxy|Sony|LG|Dell|Asus|HP|Lenovo|Acer|Breville|Philips|Panasonic|Xiaomi|Dyson|Sharp|Toshiba|Canon|Logitech)',
      caseSensitive: false,
    );
    for (final line in lines) {
      if (brandRegex.hasMatch(line) && line.length <= 65) {
        return (line, FieldConfidence.medium);
      }
    }

    return ('', FieldConfidence.missing);
  }

  static (String, FieldConfidence) _extractSerial(List<String> lines) {
    final serialRegex = RegExp(
      r'(?:số\s*seri|so\s*seri|serial\s*(?:no|number)?|s/n|sn|imei)\s*[:#\-]?\s*([A-Z0-9][A-Z0-9\-]{4,24})',
      caseSensitive: false,
    );
    for (final line in lines) {
      final m = serialRegex.firstMatch(line);
      if (m != null) {
        final value = m.group(1)!.trim().toUpperCase();
        return (value, FieldConfidence.high);
      }
    }

    // Heuristic: standalone uppercase alphanumeric token >= 8 chars containing both letters & digits
    final tokenRegex = RegExp(r'\b(?=[A-Z0-9\-]*[A-Z])(?=[A-Z0-9\-]*\d)[A-Z0-9\-]{8,20}\b');
    for (final line in lines) {
      final m = tokenRegex.firstMatch(line);
      if (m != null) {
        return (m.group(0)!, FieldConfidence.low);
      }
    }

    return ('', FieldConfidence.missing);
  }

  static (DateTime?, FieldConfidence, String?) _extractPurchaseDate(
    String text,
    DateTime now,
  ) {
    // First look for labeled purchase date
    final labeledDate = RegExp(
      r'(?:ngày\s*mua|ngay\s*mua|ngày\s*hđ|ngay\s*hd|date|purchase\s*date)\s*[:\-]?\s*(\d{1,2})[\/\-\.](\d{1,2})[\/\-\.](\d{4})',
      caseSensitive: false,
    ).firstMatch(text);

    if (labeledDate != null) {
      return _validateParsedDate(
        int.tryParse(labeledDate.group(1)!),
        int.tryParse(labeledDate.group(2)!),
        int.tryParse(labeledDate.group(3)!),
        now,
        FieldConfidence.high,
      );
    }

    // Fallback: any dd/MM/yyyy or yyyy-MM-dd
    final dmy = RegExp(r'\b(\d{1,2})[\/\-\.](\d{1,2})[\/\-\.](\d{4})\b').firstMatch(text);
    if (dmy != null) {
      return _validateParsedDate(
        int.tryParse(dmy.group(1)!),
        int.tryParse(dmy.group(2)!),
        int.tryParse(dmy.group(3)!),
        now,
        FieldConfidence.medium,
      );
    }

    final ymd = RegExp(r'\b(\d{4})[\/\-](\d{1,2})[\/\-](\d{1,2})\b').firstMatch(text);
    if (ymd != null) {
      return _validateParsedDate(
        int.tryParse(ymd.group(3)!),
        int.tryParse(ymd.group(2)!),
        int.tryParse(ymd.group(1)!),
        now,
        FieldConfidence.medium,
      );
    }

    return (null, FieldConfidence.missing, null);
  }

  static (DateTime?, FieldConfidence, String?) _validateParsedDate(
    int? day,
    int? month,
    int? year,
    DateTime now,
    FieldConfidence confidence,
  ) {
    if (day == null || month == null || year == null) {
      return (null, FieldConfidence.missing, 'Ngày mua trên chứng từ không hợp lệ.');
    }
    if (month < 1 || month > 12 || day < 1 || day > 31 || year < 2000 || year > now.year + 1) {
      return (
        null,
        FieldConfidence.low,
        'Phát hiện ngày không hợp lệ ($day/$month/$year). Vui lòng chọn lại ngày mua chính xác.',
      );
    }
    final parsed = DateTime(year, month, day);
    // Guard against Dart's DateTime overflow (e.g., 31/02 -> 03/03)
    if (parsed.day != day || parsed.month != month || parsed.year != year) {
      return (
        null,
        FieldConfidence.low,
        'Ngày mua $day/$month/$year không tồn tại trên lịch. Vui lòng kiểm tra lại.',
      );
    }
    final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    if (parsed.isAfter(tomorrow)) {
      return (
        parsed,
        FieldConfidence.low,
        'Ngày mua ($day/$month/$year) nằm trong tương lai. Hãy xác nhận lại ngày trên hóa đơn.',
      );
    }
    return (parsed, confidence, null);
  }

  static (int?, FieldConfidence, bool) _extractWarrantyMonths(String text) {
    final monthRegex = RegExp(
      r'(?:bảo\s*hành|bao\s*hanh|thời\s*hạn|thoi\s*han|warranty)\s*[:\-]?\s*(\d{1,2})\s*(?:tháng|thang|months?|th\b)',
      caseSensitive: false,
    );
    final mMonth = monthRegex.firstMatch(text);
    if (mMonth != null) {
      final months = int.tryParse(mMonth.group(1)!);
      if (months != null && months >= 1 && months <= 120) {
        return (months, FieldConfidence.high, false);
      }
    }

    final yearRegex = RegExp(
      r'(?:bảo\s*hành|bao\s*hanh|thời\s*hạn|thoi\s*han|warranty)\s*[:\-]?\s*(\d)\s*(?:năm|nam|years?)',
      caseSensitive: false,
    );
    final mYear = yearRegex.firstMatch(text);
    if (mYear != null) {
      final years = int.tryParse(mYear.group(1)!);
      if (years != null && years >= 1 && years <= 10) {
        return (years * 12, FieldConfidence.high, false);
      }
    }

    // Loose match: e.g. "12 tháng" anywhere
    final looseMonth = RegExp(r'\b(6|12|18|24|36)\s*(?:tháng|thang|months?)\b', caseSensitive: false)
        .firstMatch(text);
    if (looseMonth != null) {
      final months = int.tryParse(looseMonth.group(1)!);
      if (months != null) {
        return (months, FieldConfidence.medium, false);
      }
    }

    // Not found -> estimated default (12 months), requires explicit user confirmation!
    return (12, FieldConfidence.low, true);
  }

  static (String, FieldConfidence) _extractSeller(List<String> lines, String fullText) {
    final labelRegex = RegExp(
      r'^(?:cửa\s*hàng|cua\s*hang|nơi\s*bán|noi\s*ban|đơn\s*vị\s*bán|nhà\s*cung\s*cấp|store|seller)\s*[:\-]\s*(.+)$',
      caseSensitive: false,
    );
    for (final line in lines) {
      final m = labelRegex.firstMatch(line);
      if (m != null && m.group(1)!.trim().length >= 2) {
        return (m.group(1)!.trim(), FieldConfidence.high);
      }
    }

    final lower = fullText.toLowerCase();
    for (final store in _knownStores) {
      if (lower.contains(store.toLowerCase())) {
        return (store, FieldConfidence.high);
      }
    }

    // Fallback: first non-generic header line
    for (final line in lines.take(3)) {
      final l = line.toLowerCase();
      if (!l.contains('hóa đơn') && !l.contains('hoa don') && !l.contains('phiếu') && line.length >= 4 && line.length <= 45) {
        return (line, FieldConfidence.low);
      }
    }

    return ('', FieldConfidence.missing);
  }

  static String _inferCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('macbook') ||
        lower.contains('laptop') ||
        lower.contains('thinkpad') ||
        lower.contains('dell') ||
        lower.contains('asus') ||
        lower.contains('pc')) {
      return 'Laptop & PC';
    }
    if (lower.contains('iphone') ||
        lower.contains('ipad') ||
        lower.contains('galaxy') ||
        lower.contains('điện thoại') ||
        lower.contains('phone')) {
      return 'Điện thoại & Tablet';
    }
    if (lower.contains('tai nghe') ||
        lower.contains('airpods') ||
        lower.contains('sony') ||
        lower.contains('loa') ||
        lower.contains('headphone')) {
      return 'Âm thanh';
    }
    if (lower.contains('tv') || lower.contains('oled') || lower.contains('màn hình')) {
      return 'TV & Giải trí';
    }
    if (lower.contains('cà phê') ||
        lower.contains('nồi') ||
        lower.contains('máy giặt') ||
        lower.contains('tủ lạnh') ||
        lower.contains('điều hòa') ||
        lower.contains('breville') ||
        lower.contains('philips')) {
      return 'Gia dụng';
    }
    return ProductCategories.all.last;
  }
}

class OcrService {
  OcrService._();

  static final OcrService instance = OcrService._();

  /// Runs Google ML Kit on-device OCR across one or more captured receipt images.
  Future<OcrDraft> recognizeImages(List<CapturedImageItem> images) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final buffer = StringBuffer();
    try {
      for (final item in images) {
        final inputImage = InputImage.fromFilePath(item.filePath);
        final recognized = await recognizer.processImage(inputImage);
        if (recognized.text.trim().isNotEmpty) {
          buffer.writeln(recognized.text.trim());
        }
      }
    } finally {
      await recognizer.close();
    }

    return ReceiptParser.parse(
      rawText: buffer.toString(),
      capturedImages: images,
    );
  }

  /// Generates a realistic sample OCR draft for testing on Android Emulator without a physical camera.
  OcrDraft createSampleDraft({bool simulateBlurry = false}) {
    if (simulateBlurry) {
      return ReceiptParser.parse(
        rawText: 'HĐ 2026 ... mờ ...',
        capturedImages: const [],
      );
    }
    final now = DateTime.now();
    final sampleDate = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    final sampleText = '''
HÓA ĐƠN MUA HÀNG
Điện máy X
Sản phẩm: MacBook Air 15" (M3)
Số seri: C02M3AIR8821
Ngày mua: $sampleDate
Bảo hành: 12 tháng
''';
    return ReceiptParser.parse(
      rawText: sampleText,
      capturedImages: const [
        CapturedImageItem(
          filePath: '',
          type: DocumentType.invoice,
        ),
      ],
    );
  }
}
