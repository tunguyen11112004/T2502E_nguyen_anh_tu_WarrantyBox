import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/services/notification_service.dart';
import '../../../domain/models/product.dart';
import '../../../providers/warranty_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state_view.dart';
import '../../core/widgets/status_badge.dart';
import '../detail/device_detail_screen.dart';
import '../scan/scan_camera_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Text('WarrantyBox'),
          ],
        ),
        actions: [
          productsAsync.maybeWhen(
            data: (products) {
              final expiring = products
                  .where((p) => p.status == WarrantyStatus.expiringSoon)
                  .toList();
              return IconButton(
                tooltip: 'Nhắc hạn bảo hành',
                onPressed: () => _showRemindersSheet(context, expiring),
                icon: Badge(
                  isLabelVisible: expiring.isNotEmpty,
                  label: Text('${expiring.length}'),
                  child: const Icon(Icons.notifications_outlined),
                ),
              );
            },
            orElse: () => IconButton(
              onPressed: () {},
              icon: const Icon(Icons.notifications_outlined),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: productsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => EmptyStateView(
          icon: Icons.error_outline_rounded,
          title: 'Không thể tải dữ liệu',
          subtitle: 'Đã xảy ra lỗi khi đọc kho bảo hành cục bộ: $err',
          actionLabel: 'Thử lại',
          onAction: () => ref.read(productsProvider.notifier).refresh(),
        ),
        data: (products) {
          final activeCount = products
              .where((p) => p.status != WarrantyStatus.expired)
              .length;
          final expiringSoon = products
              .where((p) => p.status == WarrantyStatus.expiringSoon)
              .toList()
            ..sort((a, b) => a.remainingDays().compareTo(b.remainingDays()));

          return RefreshIndicator(
            onRefresh: () => ref.read(productsProvider.notifier).refresh(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                // Summary Card 1: All Devices (Blue hero card matching PDF)
                _SummaryHeroCard(
                  title: 'Thiết bị của tôi',
                  subtitle: '${products.length} thiết bị ($activeCount còn hạn)',
                  icon: Icons.shield_outlined,
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  iconBgColor: Colors.white.withValues(alpha: 0.2),
                  onTap: () {
                    ref.read(deviceStatusFilterProvider.notifier).setFilter(null);
                    ref.read(selectedTabProvider.notifier).select(1);
                  },
                ),
                const SizedBox(height: 12),

                // Summary Card 2: Expiring Soon (Soft red alert card matching PDF)
                _SummaryHeroCard(
                  title: 'Sắp hết hạn bảo hành',
                  subtitle: expiringSoon.isEmpty
                      ? 'Tất cả thiết bị còn hạn an toàn'
                      : '${expiringSoon.length} thiết bị cần chú ý trong 30 ngày tới',
                  icon: Icons.warning_rounded,
                  backgroundColor: const Color(0xFFFFE4E6),
                  foregroundColor: const Color(0xFF9F1239),
                  iconBgColor: const Color(0xFFE11D48),
                  iconColor: Colors.white,
                  onTap: () {
                    ref
                        .read(deviceStatusFilterProvider.notifier)
                        .setFilter(WarrantyStatus.expiringSoon);
                    ref.read(selectedTabProvider.notifier).select(1);
                  },
                ),
                const SizedBox(height: 16),

                // Camera-first quick scan banner
                _QuickScanCard(
                  onScanPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ScanCameraScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 22),

                // Section Header: Recent Devices
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Thiết bị gần đây',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        ref
                            .read(deviceStatusFilterProvider.notifier)
                            .setFilter(null);
                        ref.read(selectedTabProvider.notifier).select(1);
                      },
                      child: const Text('Xem tất cả'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                if (products.isEmpty)
                  EmptyStateView(
                    icon: Icons.document_scanner_outlined,
                    title: 'Chưa có thiết bị nào',
                    subtitle:
                        'Chụp hóa đơn hoặc phiếu bảo hành để WarrantyBox tự động trích xuất thông tin và nhắc hạn cho bạn.',
                    actionLabel: 'Quét hóa đơn đầu tiên',
                    onAction: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ScanCameraScreen(),
                        ),
                      );
                    },
                  )
                else
                  ...products.take(5).map(
                        (product) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _DeviceListTileCard(
                            product: product,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      DeviceDetailScreen(productId: product.id),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showRemindersSheet(BuildContext context, List<Product> expiring) {
    final dateFmt = DateFormat('dd/MM/yyyy');
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Nhắc hạn bảo hành',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Hệ thống tự động nhắc trước 30 ngày, 7 ngày và 1 ngày khi thiết bị sắp hết hạn.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                if (expiring.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Hiện chưa có thiết bị nào sắp hết hạn trong 30 ngày tới.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                else
                  ...expiring.map(
                    (p) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: AppColors.warningSoft,
                        child: Icon(
                          ProductCategories.iconFor(p.category),
                          color: AppColors.warning,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        p.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Hết hạn: ${dateFmt.format(p.warrantyEndDate)} • ${p.remainingLabel()}',
                      ),
                      trailing: TextButton(
                        onPressed: () async {
                          final ok = await NotificationService.instance
                              .showInstantReminder(p);
                          if (context.mounted) {
                            Navigator.of(sheetCtx).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? 'Đã gửi thông báo nhắc hạn cho ${p.name}'
                                      : 'Không thể gửi thông báo (kiểm tra quyền thông báo trên thiết bị)',
                                ),
                              ),
                            );
                          }
                        },
                        child: const Text('Thử nhắc'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SummaryHeroCard extends StatelessWidget {
  const _SummaryHeroCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.iconBgColor,
    this.iconColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color iconBgColor;
  final Color? iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: iconColor ?? foregroundColor,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: foregroundColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: foregroundColor.withValues(alpha: 0.88),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: foregroundColor.withValues(alpha: 0.85),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickScanCard extends StatelessWidget {
  const _QuickScanCard({required this.onScanPressed});

  final VoidCallback onScanPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.document_scanner_rounded,
              color: AppColors.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quét hóa đơn bằng AI/OCR',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Tự trích xuất sản phẩm, ngày mua, hạn BH & seri',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onScanPressed,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Quét ngay'),
          ),
        ],
      ),
    );
  }
}

class _DeviceListTileCard extends StatelessWidget {
  const _DeviceListTileCard({
    required this.product,
    required this.onTap,
  });

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  ProductCategories.iconFor(product.category),
                  color: AppColors.primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        WarrantyStatusBadge(
                          status: product.status,
                          customLabel: product.remainingLabel(),
                          compact: true,
                        ),
                        if (product.seller.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              product.seller,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
