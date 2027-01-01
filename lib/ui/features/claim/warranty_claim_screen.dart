import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../domain/models/claim.dart';
import '../../../domain/models/product.dart';
import '../../../providers/warranty_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state_view.dart';
import '../../core/widgets/image_preview_dialog.dart';

class WarrantyClaimScreen extends ConsumerStatefulWidget {
  const WarrantyClaimScreen({super.key, this.preselectedProductId});

  final String? preselectedProductId;

  @override
  ConsumerState<WarrantyClaimScreen> createState() =>
      _WarrantyClaimScreenState();
}

class _WarrantyClaimScreenState extends ConsumerState<WarrantyClaimScreen> {
  final _formKey = GlobalKey<FormState>();
  final _issueCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _dateFmt = DateFormat('dd/MM/yyyy');
  final _picker = ImagePicker();

  String? _selectedProductId;
  final List<String> _attachmentPaths = [];
  bool _confirmManualExport = false;
  bool _isSubmitting = false;

  static const List<String> _quickIssues = [
    'Không lên nguồn / sập nguồn đột ngột',
    'Pin tụt nhanh / chai pin',
    'Màn hình sọc / điểm chết',
    'Loa rè / lỗi âm thanh',
    'Lỗi cổng sạc / kết nối',
  ];

  @override
  void initState() {
    super.initState();
    _selectedProductId = widget.preselectedProductId;
  }

  @override
  void dispose() {
    _issueCtrl.dispose();
    _contactCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 85);
      if (picked != null && mounted) {
        setState(() => _attachmentPaths.add(picked.path));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể đính kèm ảnh: $e')),
      );
    }
  }

  String _buildExportDossier(Product product, String issue, String contact) {
    final buffer = StringBuffer()
      ..writeln('=== HỒ SƠ YÊU CẦU BẢO HÀNH (WarrantyBox) ===')
      ..writeln('Thiết bị: ${product.name}')
      ..writeln('Phân loại: ${product.category}')
      ..writeln(
        'Số seri (S/N): ${product.serialNumber.isEmpty ? 'Chưa cập nhật' : product.serialNumber}',
      )
      ..writeln('Ngày mua: ${_dateFmt.format(product.purchaseDate)}')
      ..writeln(
        'Hạn bảo hành: ${_dateFmt.format(product.warrantyEndDate)} (${product.remainingLabel()})',
      )
      ..writeln(
        'Cửa hàng / Nơi bán: ${product.seller.isEmpty ? 'Chưa cập nhật' : product.seller}',
      )
      ..writeln('Kênh liên hệ: ${contact.isEmpty ? 'CSKH cửa hàng' : contact}')
      ..writeln('--------------------------------------------')
      ..writeln('Mô tả lỗi: $issue')
      ..writeln('Số ảnh đính kèm: ${_attachmentPaths.length}')
      ..writeln('Ngày lập hồ sơ: ${_dateFmt.format(DateTime.now())}');
    return buffer.toString();
  }

  Future<void> _createAndExportClaim(Product product) async {
    if (!_formKey.currentState!.validate()) return;

    if (!_confirmManualExport) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng xác nhận xuất hồ sơ bảo hành (ứng dụng không tự động gửi khi chưa được bạn đồng ý).',
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final issue = _issueCtrl.text.trim();
      final contact = _contactCtrl.text.trim().isEmpty
          ? product.seller
          : _contactCtrl.text.trim();

      final claim = Claim(
        id: const Uuid().v4(),
        productId: product.id,
        issue: issue,
        status: ClaimStatus.readyToSend,
        attachmentPaths: List<String>.from(_attachmentPaths),
        contactChannel: contact,
        createdAt: DateTime.now(),
      );

      await ref.read(claimsProvider.notifier).addClaim(claim);
      final dossierText = _buildExportDossier(product, issue, contact);

      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _issueCtrl.clear();
        _attachmentPaths.clear();
        _confirmManualExport = false;
      });

      await _showExportDialog(dossierText, claim.attachmentPaths);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tạo yêu cầu bảo hành thất bại: $e')),
      );
    }
  }

  Future<void> _showExportDialog(
    String dossierText,
    List<String> attachments,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: AppColors.success),
            SizedBox(width: 8),
            Expanded(child: Text('Đã xuất hồ sơ bảo hành')),
          ],
        ),
        content: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              dossierText,
              style: const TextStyle(fontSize: 12.5, height: 1.45),
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: dossierText));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Đã sao chép hồ sơ vào clipboard!')),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Sao chép'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final existingFiles = attachments
                  .where((p) => p.isNotEmpty && File(p).existsSync())
                  .map(XFile.new)
                  .toList();
              await SharePlus.instance.share(
                ShareParams(
                  text: dossierText,
                  subject: 'Hồ sơ yêu cầu bảo hành - WarrantyBox',
                  files: existingFiles.isNotEmpty ? existingFiles : null,
                ),
              );
            },
            icon: const Icon(Icons.share_rounded, size: 18),
            label: const Text('Chia sẻ / Gửi CSKH'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    final claimsAsync = ref.watch(claimsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yêu cầu bảo hành'),
      ),
      body: productsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi tải thiết bị: $e')),
        data: (products) {
          if (products.isEmpty) {
            return const EmptyStateView(
              icon: Icons.support_agent_rounded,
              title: 'Chưa có thiết bị để bảo hành',
              subtitle:
                  'Hãy quét hóa đơn và lưu thiết bị vào WarrantyBox trước khi tạo yêu cầu bảo hành.',
            );
          }

          final selectedProduct = products.firstWhere(
            (p) => p.id == _selectedProductId,
            orElse: () => products.first,
          );
          _selectedProductId ??= selectedProduct.id;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              // Create Claim Form Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tạo hồ sơ yêu cầu bảo hành',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Select Product
                        DropdownButtonFormField<String>(
                          initialValue: selectedProduct.id,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Chọn thiết bị *',
                            prefixIcon: Icon(Icons.devices_rounded),
                          ),
                          items: products
                              .map(
                                (p) => DropdownMenuItem<String>(
                                  value: p.id,
                                  child: Text(
                                    '${p.name} (${p.remainingLabel()})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            setState(() {
                              _selectedProductId = val;
                              final p = products.firstWhere((e) => e.id == val);
                              if (_contactCtrl.text.isEmpty) {
                                _contactCtrl.text = p.seller;
                              }
                            });
                          },
                        ),
                        const SizedBox(height: 14),

                        // Quick Issue Chips
                        const Text(
                          'Chọn nhanh mô tả lỗi',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: _quickIssues
                              .map(
                                (issue) => ActionChip(
                                  label: Text(
                                    issue,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onPressed: () {
                                    setState(() => _issueCtrl.text = issue);
                                  },
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 10),

                        // Issue Description
                        TextFormField(
                          controller: _issueCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Mô tả lỗi gặp phải *',
                            hintText:
                                'Mô tả ngắn tình trạng lỗi, thời điểm xảy ra...',
                          ),
                          validator: (v) {
                            if (v == null || v.trim().length < 5) {
                              return 'Vui lòng mô tả ngắn tình trạng lỗi (ít nhất 5 ký tự)';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),

                        // Store / CSKH Contact
                        TextFormField(
                          controller: _contactCtrl,
                          decoration: InputDecoration(
                            labelText: 'Cửa hàng / Trung tâm bảo hành',
                            hintText: selectedProduct.seller.isEmpty
                                ? 'VD: Điện máy X - Hotline 1800...'
                                : selectedProduct.seller,
                            prefixIcon: const Icon(Icons.storefront_rounded),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Attach error photos
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Ảnh hiện trạng lỗi',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Row(
                              children: [
                                TextButton.icon(
                                  onPressed: () =>
                                      _pickAttachment(ImageSource.camera),
                                  icon: const Icon(Icons.camera_alt_outlined, size: 17),
                                  label: const Text('Chụp'),
                                ),
                                TextButton.icon(
                                  onPressed: () =>
                                      _pickAttachment(ImageSource.gallery),
                                  icon: const Icon(Icons.photo_outlined, size: 17),
                                  label: const Text('Thư viện'),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (_attachmentPaths.isNotEmpty) ...[
                          SizedBox(
                            height: 76,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _attachmentPaths.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final path = _attachmentPaths[index];
                                return Stack(
                                  children: [
                                    GestureDetector(
                                      onTap: () => ImagePreviewDialog.show(
                                        context,
                                        filePath: path,
                                        title: 'Ảnh lỗi đính kèm',
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.file(
                                          File(path),
                                          width: 76,
                                          height: 76,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 2,
                                      right: 2,
                                      child: GestureDetector(
                                        onTap: () => setState(
                                          () => _attachmentPaths.removeAt(index),
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: const BoxDecoration(
                                            color: Colors.black87,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.close,
                                            size: 13,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Explicit confirmation checkbox (Business Rule #4)
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: CheckboxListTile(
                            value: _confirmManualExport,
                            onChanged: (v) => setState(
                              () => _confirmManualExport = v ?? false,
                            ),
                            controlAffinity: ListTileControlAffinity.leading,
                            title: const Text(
                              'Xác nhận tạo & xuất hồ sơ bảo hành',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: const Text(
                              'WarrantyBox chỉ xuất hồ sơ để bạn chủ động gửi cửa hàng/CSKH, không tự động gửi đi.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _isSubmitting
                                ? null
                                : () => _createAndExportClaim(selectedProduct),
                            icon: const Icon(Icons.description_outlined),
                            label: Text(
                              _isSubmitting
                                  ? 'Đang tạo hồ sơ...'
                                  : 'Xuất hồ sơ yêu cầu bảo hành',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // Claims History
              const Text(
                'Lịch sử yêu cầu bảo hành',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              claimsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Lỗi tải lịch sử: $e'),
                data: (claims) {
                  if (claims.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'Chưa có yêu cầu bảo hành nào được tạo.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: claims.map((claim) {
                      final productMatch = products
                          .where((p) => p.id == claim.productId)
                          .toList();
                      final product =
                          productMatch.isNotEmpty ? productMatch.first : null;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        product?.name ?? 'Thiết bị đã xóa',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: claim.status.color
                                            .withValues(alpha: 0.12),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        claim.status.label,
                                        style: TextStyle(
                                          color: claim.status.color,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  claim.issue,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _dateFmt.format(claim.createdAt),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        if (product != null)
                                          TextButton(
                                            onPressed: () {
                                              final text = _buildExportDossier(
                                                product,
                                                claim.issue,
                                                claim.contactChannel,
                                              );
                                              _showExportDialog(
                                                text,
                                                claim.attachmentPaths,
                                              );
                                            },
                                            child: const Text('Xuất lại'),
                                          ),
                                        PopupMenuButton<ClaimStatus>(
                                          tooltip: 'Cập nhật trạng thái',
                                          icon: const Icon(
                                            Icons.more_horiz_rounded,
                                            size: 20,
                                          ),
                                          onSelected: (nextStatus) {
                                            ref
                                                .read(claimsProvider.notifier)
                                                .updateStatus(
                                                  claim.id,
                                                  nextStatus,
                                                );
                                          },
                                          itemBuilder: (_) => ClaimStatus.values
                                              .map(
                                                (st) => PopupMenuItem(
                                                  value: st,
                                                  child: Text(st.label),
                                                ),
                                              )
                                              .toList(),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
