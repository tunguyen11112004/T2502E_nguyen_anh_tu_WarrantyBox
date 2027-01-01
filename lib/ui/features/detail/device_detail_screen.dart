import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../data/services/notification_service.dart';
import '../../../domain/models/document.dart';
import '../../../domain/models/product.dart';
import '../../../providers/warranty_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/image_preview_dialog.dart';
import '../../core/widgets/status_badge.dart';
import '../claim/warranty_claim_screen.dart';

class DeviceDetailScreen extends ConsumerStatefulWidget {
  const DeviceDetailScreen({super.key, required this.productId});

  final String productId;

  @override
  ConsumerState<DeviceDetailScreen> createState() => _DeviceDetailScreenState();
}

class _DeviceDetailScreenState extends ConsumerState<DeviceDetailScreen> {
  final _dateFmt = DateFormat('dd/MM/yyyy');
  final _picker = ImagePicker();

  Future<void> _addDocumentImage(Product product, ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 88);
      if (picked == null) return;

      final doc = WarrantyDocument(
        id: const Uuid().v4(),
        productId: product.id,
        type: DocumentType.invoice,
        filePath: picked.path,
        createdAt: DateTime.now(),
      );
      await ref.read(productRepositoryProvider).addDocument(doc);

      if (product.imagePath == null || product.imagePath!.isEmpty) {
        await ref
            .read(productsProvider.notifier)
            .updateProduct(product.copyWith(imagePath: picked.path));
      }

      ref.invalidate(productDocumentsProvider(product.id));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã đính kèm ảnh chứng từ gốc.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể thêm ảnh: $e')),
      );
    }
  }

  void _showAddDocumentOptions(Product product) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: AppColors.primary),
              title: const Text('Chụp ảnh chứng từ mới'),
              onTap: () {
                Navigator.of(ctx).pop();
                _addDocumentImage(product, ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: AppColors.primary),
              title: const Text('Chọn ảnh từ thư viện'),
              onTap: () {
                Navigator.of(ctx).pop();
                _addDocumentImage(product, ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editNotes(Product product) async {
    final ctrl = TextEditingController(text: product.notes);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cập nhật ghi chú'),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Nhập thông tin bảo hành, hotline, phụ kiện đi kèm...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (updated != null && mounted) {
      await ref
          .read(productsProvider.notifier)
          .updateProduct(product.copyWith(notes: updated));
    }
  }

  Future<void> _confirmDelete(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa hồ sơ thiết bị?'),
        content: Text(
          'Bạn có chắc muốn xóa "${product.name}" khỏi WarrantyBox? Mọi lịch nhắc hạn cho thiết bị này sẽ bị hủy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(productsProvider.notifier).deleteProduct(product.id);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã xóa "${product.name}".')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    final docsAsync = ref.watch(productDocumentsProvider(widget.productId));

    return productsAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Chi tiết bảo hành')),
        body: Center(child: Text('Lỗi tải thiết bị: $e')),
      ),
      data: (products) {
        final match = products.where((p) => p.id == widget.productId).toList();
        if (match.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Chi tiết bảo hành')),
            body: const Center(child: Text('Không tìm thấy hồ sơ thiết bị.')),
          );
        }
        final product = match.first;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Chi tiết bảo hành'),
            actions: [
              IconButton(
                tooltip: 'Thử gửi thông báo nhắc hạn',
                onPressed: () async {
                  final ok = await NotificationService.instance
                      .showInstantReminder(product);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Đã gửi thông báo nhắc hạn cho ${product.name}!'
                            : 'Kiểm tra quyền thông báo để nhận nhắc hạn.',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.notifications_active_outlined),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'delete') _confirmDelete(product);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                        SizedBox(width: 8),
                        Text('Xóa thiết bị', style: TextStyle(color: AppColors.danger)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: [
              // Product Hero Header Card (matching PDF screen 3)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              ProductCategories.iconFor(product.category),
                              size: 34,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                WarrantyStatusBadge(status: product.status),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Tiến độ bảo hành (${product.warrantyMonths} tháng)',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            product.remainingLabel(),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: product.status.color,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: product.elapsedProgress(),
                          minHeight: 8,
                          backgroundColor: AppColors.background,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            product.status.color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Warranty Details Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _InfoRow(
                        icon: Icons.calendar_today_rounded,
                        label: 'Ngày mua',
                        value: _dateFmt.format(product.purchaseDate),
                      ),
                      const Divider(height: 22),
                      _InfoRow(
                        icon: Icons.verified_user_outlined,
                        label: 'Hạn bảo hành',
                        value:
                            '${_dateFmt.format(product.warrantyEndDate)} (${product.remainingLabel()})',
                      ),
                      const Divider(height: 22),
                      _InfoRow(
                        icon: Icons.qr_code_2_rounded,
                        label: 'Số seri (S/N)',
                        value: product.serialNumber.isEmpty
                            ? 'Chưa cập nhật'
                            : product.serialNumber,
                        trailing: product.serialNumber.isNotEmpty
                            ? IconButton(
                                tooltip: 'Sao chép số seri',
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: product.serialNumber),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Đã sao chép số seri!'),
                                    ),
                                  );
                                },
                                icon: const Icon(
                                  Icons.copy_rounded,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                              )
                            : null,
                      ),
                      const Divider(height: 22),
                      _InfoRow(
                        icon: Icons.storefront_rounded,
                        label: 'Cửa hàng / Nơi bán',
                        value: product.seller.isEmpty
                            ? 'Chưa cập nhật'
                            : product.seller,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Notes Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Ghi chú bảo hành',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _editNotes(product),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Sửa'),
                          ),
                        ],
                      ),
                      Text(
                        product.notes.isEmpty
                            ? 'Chưa có ghi chú. Chạm "Sửa" để thêm hotline CSKH hoặc điều kiện bảo hành.'
                            : product.notes,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Original Documents & Invoices Section
              const Text(
                'Hóa đơn & chứng từ gốc',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              docsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Không tải được chứng từ: $e'),
                data: (docs) {
                  return SizedBox(
                    height: 112,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        ...docs.map((doc) {
                          final file = File(doc.filePath);
                          final exists =
                              doc.filePath.isNotEmpty && file.existsSync();
                          return Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: GestureDetector(
                              onTap: () => ImagePreviewDialog.show(
                                context,
                                filePath: doc.filePath,
                                title: doc.type,
                              ),
                              child: Container(
                                width: 106,
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.border),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (exists)
                                      Image.file(file, fit: BoxFit.cover)
                                    else
                                      const Center(
                                        child: Icon(
                                          Icons.receipt_long_rounded,
                                          color: AppColors.textMuted,
                                          size: 32,
                                        ),
                                      ),
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        color: Colors.black54,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 4,
                                        ),
                                        child: Text(
                                          doc.type,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                        // "+ Thêm ảnh" button matching PDF screen 3
                        InkWell(
                          onTap: () => _showAddDocumentOptions(product),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 106,
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.4),
                                style: BorderStyle.solid,
                              ),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.add_a_photo_outlined,
                                  color: AppColors.primary,
                                  size: 26,
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Thêm ảnh',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          WarrantyClaimScreen(preselectedProductId: product.id),
                    ),
                  );
                },
                icon: const Icon(Icons.support_agent_rounded),
                label: const Text('Yêu cầu bảo hành'),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
