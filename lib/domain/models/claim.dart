import 'dart:convert';
import 'package:material_ui/material_ui.dart';

enum ClaimStatus {
  draft,
  readyToSend,
  submitted,
  completed,
}

extension ClaimStatusX on ClaimStatus {
  String get value => name;

  String get label {
    switch (this) {
      case ClaimStatus.draft:
        return 'Bản nháp';
      case ClaimStatus.readyToSend:
        return 'Đã xuất hồ sơ';
      case ClaimStatus.submitted:
        return 'Đã liên hệ cửa hàng';
      case ClaimStatus.completed:
        return 'Hoàn tất';
    }
  }

  Color get color {
    switch (this) {
      case ClaimStatus.draft:
        return const Color(0xFF64748B);
      case ClaimStatus.readyToSend:
        return const Color(0xFF2563EB);
      case ClaimStatus.submitted:
        return const Color(0xFFD97706);
      case ClaimStatus.completed:
        return const Color(0xFF16A34A);
    }
  }

  static ClaimStatus fromString(String value) {
    return ClaimStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ClaimStatus.readyToSend,
    );
  }
}

class Claim {
  const Claim({
    required this.id,
    required this.productId,
    required this.issue,
    required this.status,
    required this.createdAt,
    this.attachmentPaths = const [],
    this.contactChannel = '',
  });

  final String id;
  final String productId;
  final String issue;
  final ClaimStatus status;
  final DateTime createdAt;
  final List<String> attachmentPaths;
  final String contactChannel;

  Claim copyWith({
    String? id,
    String? productId,
    String? issue,
    ClaimStatus? status,
    DateTime? createdAt,
    List<String>? attachmentPaths,
    String? contactChannel,
  }) {
    return Claim(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      issue: issue ?? this.issue,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      attachmentPaths: attachmentPaths ?? this.attachmentPaths,
      contactChannel: contactChannel ?? this.contactChannel,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'productId': productId,
      'issue': issue,
      'status': status.value,
      'attachmentPaths': jsonEncode(attachmentPaths),
      'contactChannel': contactChannel,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Claim.fromMap(Map<String, Object?> map) {
    final rawPaths = map['attachmentPaths'] as String?;
    List<String> paths = const [];
    if (rawPaths != null && rawPaths.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPaths);
        if (decoded is List) {
          paths = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {
        paths = const [];
      }
    }
    return Claim(
      id: map['id']! as String,
      productId: map['productId']! as String,
      issue: map['issue']! as String,
      status: ClaimStatusX.fromString((map['status'] as String?) ?? ''),
      attachmentPaths: paths,
      contactChannel: (map['contactChannel'] as String?) ?? '',
      createdAt: DateTime.parse(map['createdAt']! as String),
    );
  }
}
