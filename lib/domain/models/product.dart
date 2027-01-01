import 'package:material_ui/material_ui.dart';

enum WarrantyStatus {
  active,
  expiringSoon,
  expired,
}

extension WarrantyStatusX on WarrantyStatus {
  String get label {
    switch (this) {
      case WarrantyStatus.active:
        return 'Đang bảo hành';
      case WarrantyStatus.expiringSoon:
        return 'Sắp hết hạn';
      case WarrantyStatus.expired:
        return 'Đã hết hạn';
    }
  }

  Color get color {
    switch (this) {
      case WarrantyStatus.active:
        return const Color(0xFF16A34A);
      case WarrantyStatus.expiringSoon:
        return const Color(0xFFEA580C);
      case WarrantyStatus.expired:
        return const Color(0xFF64748B);
    }
  }

  Color get backgroundColor {
    switch (this) {
      case WarrantyStatus.active:
        return const Color(0xFFDCFCE7);
      case WarrantyStatus.expiringSoon:
        return const Color(0xFFFFEDD5);
      case WarrantyStatus.expired:
        return const Color(0xFFF1F5F9);
    }
  }

  IconData get icon {
    switch (this) {
      case WarrantyStatus.active:
        return Icons.verified_rounded;
      case WarrantyStatus.expiringSoon:
        return Icons.warning_amber_rounded;
      case WarrantyStatus.expired:
        return Icons.history_toggle_off_rounded;
    }
  }
}

class ProductCategories {
  static const List<String> all = [
    'Laptop & PC',
    'Điện thoại & Tablet',
    'Âm thanh',
    'Gia dụng',
    'TV & Giải trí',
    'Phụ kiện & Khác',
  ];

  static IconData iconFor(String category) {
    switch (category) {
      case 'Laptop & PC':
        return Icons.laptop_mac_rounded;
      case 'Điện thoại & Tablet':
        return Icons.smartphone_rounded;
      case 'Âm thanh':
        return Icons.headphones_rounded;
      case 'Gia dụng':
        return Icons.coffee_maker_rounded;
      case 'TV & Giải trí':
        return Icons.tv_rounded;
      default:
        return Icons.devices_other_rounded;
    }
  }
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.purchaseDate,
    required this.warrantyMonths,
    required this.warrantyEndDate,
    required this.serialNumber,
    required this.seller,
    this.imagePath,
    this.notes = '',
    this.isWarrantyConfirmed = true,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String category;
  final DateTime purchaseDate;
  final int warrantyMonths;
  final DateTime warrantyEndDate;
  final String serialNumber;
  final String seller;
  final String? imagePath;
  final String notes;
  final bool isWarrantyConfirmed;
  final DateTime createdAt;

  /// Calculates warranty end date safely by adding months to [purchaseDate].
  static DateTime calculateEndDate(DateTime purchaseDate, int warrantyMonths) {
    final totalMonths = purchaseDate.month - 1 + warrantyMonths;
    final targetYear = purchaseDate.year + totalMonths ~/ 12;
    final targetMonth = totalMonths % 12 + 1;
    final lastDayOfTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    final targetDay = purchaseDate.day > lastDayOfTargetMonth
        ? lastDayOfTargetMonth
        : purchaseDate.day;
    return DateTime(targetYear, targetMonth, targetDay);
  }

  /// Remaining days from [now] (defaults to today) until [warrantyEndDate].
  int remainingDays([DateTime? now]) {
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final end = DateTime(
      warrantyEndDate.year,
      warrantyEndDate.month,
      warrantyEndDate.day,
    );
    return end.difference(today).inDays;
  }

  /// Warranty status based on remaining days:
  /// - < 0 days: expired
  /// - 0..30 days: expiringSoon
  /// - > 30 days: active
  WarrantyStatus statusAt([DateTime? now]) {
    final days = remainingDays(now);
    if (days < 0) return WarrantyStatus.expired;
    if (days <= 30) return WarrantyStatus.expiringSoon;
    return WarrantyStatus.active;
  }

  WarrantyStatus get status => statusAt();

  /// Human-readable remaining duration in Vietnamese.
  String remainingLabel([DateTime? now]) {
    final days = remainingDays(now);
    if (days < 0) {
      final overdue = days.abs();
      if (overdue >= 365) {
        return 'Hết hạn ${overdue ~/ 365} năm trước';
      }
      if (overdue >= 30) {
        return 'Hết hạn ${overdue ~/ 30} tháng trước';
      }
      return 'Hết hạn $overdue ngày trước';
    }
    if (days == 0) return 'Hết hạn hôm nay';
    if (days < 30) return 'Còn $days ngày';
    if (days < 365) {
      final months = (days / 30).floor();
      return 'Còn $months tháng';
    }
    final years = days ~/ 365;
    final remMonths = (days % 365) ~/ 30;
    if (remMonths == 0) return 'Còn $years năm';
    return 'Còn $years năm $remMonths tháng';
  }

  /// Progress ratio [0.0..1.0] of warranty period elapsed.
  double elapsedProgress([DateTime? now]) {
    final total = warrantyEndDate.difference(purchaseDate).inDays;
    if (total <= 0) return 1.0;
    final reference = now ?? DateTime.now();
    final elapsed = reference.difference(purchaseDate).inDays;
    return (elapsed / total).clamp(0.0, 1.0);
  }

  Product copyWith({
    String? id,
    String? name,
    String? category,
    DateTime? purchaseDate,
    int? warrantyMonths,
    DateTime? warrantyEndDate,
    String? serialNumber,
    String? seller,
    String? imagePath,
    String? notes,
    bool? isWarrantyConfirmed,
    DateTime? createdAt,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      warrantyMonths: warrantyMonths ?? this.warrantyMonths,
      warrantyEndDate: warrantyEndDate ?? this.warrantyEndDate,
      serialNumber: serialNumber ?? this.serialNumber,
      seller: seller ?? this.seller,
      imagePath: imagePath ?? this.imagePath,
      notes: notes ?? this.notes,
      isWarrantyConfirmed: isWarrantyConfirmed ?? this.isWarrantyConfirmed,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'purchaseDate': purchaseDate.toIso8601String(),
      'warrantyMonths': warrantyMonths,
      'warrantyEndDate': warrantyEndDate.toIso8601String(),
      'serialNumber': serialNumber,
      'seller': seller,
      'imagePath': imagePath,
      'notes': notes,
      'isWarrantyConfirmed': isWarrantyConfirmed ? 1 : 0,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Product.fromMap(Map<String, Object?> map) {
    return Product(
      id: map['id']! as String,
      name: map['name']! as String,
      category: map['category']! as String,
      purchaseDate: DateTime.parse(map['purchaseDate']! as String),
      warrantyMonths: map['warrantyMonths']! as int,
      warrantyEndDate: DateTime.parse(map['warrantyEndDate']! as String),
      serialNumber: (map['serialNumber'] as String?) ?? '',
      seller: (map['seller'] as String?) ?? '',
      imagePath: map['imagePath'] as String?,
      notes: (map['notes'] as String?) ?? '',
      isWarrantyConfirmed: (map['isWarrantyConfirmed'] as int? ?? 1) == 1,
      createdAt: DateTime.parse(map['createdAt']! as String),
    );
  }
}
