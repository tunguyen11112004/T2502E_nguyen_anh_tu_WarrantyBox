import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ocr_draft.dart';
import '../../../domain/models/product.dart';
import '../theme/app_theme.dart';

class WarrantyStatusBadge extends StatelessWidget {
  const WarrantyStatusBadge({
    super.key,
    required this.status,
    this.customLabel,
    this.compact = false,
  });

  final WarrantyStatus status;
  final String? customLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: status.backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            status.icon,
            size: compact ? 13 : 15,
            color: status.color,
          ),
          const SizedBox(width: 5),
          Text(
            customLabel ?? status.label,
            style: TextStyle(
              color: status.color,
              fontSize: compact ? 12 : 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class ConfidenceBadge extends StatelessWidget {
  const ConfidenceBadge({super.key, required this.confidence});

  final FieldConfidence confidence;

  @override
  Widget build(BuildContext context) {
    Color fg;
    Color bg;
    IconData icon;
    switch (confidence) {
      case FieldConfidence.high:
        fg = AppColors.success;
        bg = AppColors.successSoft;
        icon = Icons.check_circle_rounded;
      case FieldConfidence.medium:
        fg = AppColors.primary;
        bg = AppColors.primarySoft;
        icon = Icons.info_outline_rounded;
      case FieldConfidence.low:
        fg = AppColors.warning;
        bg = AppColors.warningSoft;
        icon = Icons.warning_amber_rounded;
      case FieldConfidence.missing:
        fg = AppColors.danger;
        bg = AppColors.dangerSoft;
        icon = Icons.error_outline_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            confidence.label,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
