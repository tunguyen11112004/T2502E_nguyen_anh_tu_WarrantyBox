enum FieldConfidence {
  high,
  medium,
  low,
  missing,
}

extension FieldConfidenceX on FieldConfidence {
  String get label {
    switch (this) {
      case FieldConfidence.high:
        return 'Tin cậy cao';
      case FieldConfidence.medium:
        return 'Cần kiểm tra';
      case FieldConfidence.low:
        return 'Độ tin cậy thấp';
      case FieldConfidence.missing:
        return 'Chưa nhận diện';
    }
  }
}

class CapturedImageItem {
  const CapturedImageItem({
    required this.filePath,
    required this.type,
  });

  final String filePath;
  final String type;
}

class OcrDraft {
  const OcrDraft({
    required this.rawText,
    required this.capturedImages,
    this.productName = '',
    this.nameConfidence = FieldConfidence.missing,
    this.category = 'Phụ kiện & Khác',
    this.purchaseDate,
    this.purchaseDateConfidence = FieldConfidence.missing,
    this.warrantyMonths,
    this.warrantyMonthsConfidence = FieldConfidence.missing,
    this.isWarrantyEstimated = true,
    this.serialNumber = '',
    this.serialConfidence = FieldConfidence.missing,
    this.seller = '',
    this.sellerConfidence = FieldConfidence.missing,
    this.isBlurryOrUnreadable = false,
    this.warnings = const [],
  });

  final String rawText;
  final List<CapturedImageItem> capturedImages;
  final String productName;
  final FieldConfidence nameConfidence;
  final String category;
  final DateTime? purchaseDate;
  final FieldConfidence purchaseDateConfidence;
  final int? warrantyMonths;
  final FieldConfidence warrantyMonthsConfidence;

  /// True when warranty duration was NOT explicitly found on the document.
  /// Per business rules, estimated duration must be explicitly confirmed by user.
  final bool isWarrantyEstimated;

  final String serialNumber;
  final FieldConfidence serialConfidence;
  final String seller;
  final FieldConfidence sellerConfidence;
  final bool isBlurryOrUnreadable;
  final List<String> warnings;

  bool get hasLowConfidenceFields =>
      nameConfidence != FieldConfidence.high ||
      purchaseDateConfidence != FieldConfidence.high ||
      warrantyMonthsConfidence != FieldConfidence.high ||
      serialConfidence != FieldConfidence.high;
}
