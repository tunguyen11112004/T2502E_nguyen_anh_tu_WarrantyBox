class DocumentType {
  static const String invoice = 'Hóa đơn mua hàng';
  static const String warrantyCard = 'Phiếu bảo hành';
  static const String serialLabel = 'Tem số seri';
  static const String other = 'Tài liệu khác';

  static const List<String> all = [
    invoice,
    warrantyCard,
    serialLabel,
    other,
  ];
}

class WarrantyDocument {
  const WarrantyDocument({
    required this.id,
    required this.productId,
    required this.type,
    required this.filePath,
    required this.createdAt,
  });

  final String id;
  final String productId;
  final String type;
  final String filePath;
  final DateTime createdAt;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'productId': productId,
      'type': type,
      'filePath': filePath,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory WarrantyDocument.fromMap(Map<String, Object?> map) {
    return WarrantyDocument(
      id: map['id']! as String,
      productId: map['productId']! as String,
      type: map['type']! as String,
      filePath: map['filePath']! as String,
      createdAt: DateTime.parse(map['createdAt']! as String),
    );
  }
}
