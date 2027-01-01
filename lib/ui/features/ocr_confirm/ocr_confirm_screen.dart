import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../domain/models/document.dart';
import '../../../domain/models/ocr_draft.dart';
import '../../../domain/models/product.dart';
import '../../../providers/warranty_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/image_preview_dialog.dart';
import '../../core/widgets/status_badge.dart';
import '../detail/device_detail_screen.dart';
import '../scan/scan_camera_screen.dart';

class OcrConfirmScreen extends ConsumerStatefulWidget {
  const OcrConfirmScreen({super.key, required this.draft});

  final OcrDraft draft;

  @override
  ConsumerState<OcrConfirmScreen> createState() => _OcrConfirmScreenState();
}

class _OcrConfirmScreenState extends ConsumerState<OcrConfirmScreen> {
  final _formKey = GlobalKey<FormState>();
  final _dateFmt = DateFormat('dd/MM/yyyy');

  late final TextEditingController _nameCtrl;
  late final TextEditingController _serialCtrl;
  late final TextEditingController _sellerCtrl;
  late final TextEditingController _notesCtrl;

  late String _selectedCategory;
  DateTime? _purchaseDate;
  late int _warrantyMonths;
  late bool _userConfirmedEstimatedWarranty;
  bool _isSaving = false;

  static const List<int> _quickMonths = [6, 12, 18, 24, 36];
  static const List<String> _quickStores = [
    'Điện máy X',
    'CellphoneS',
    'FPT Shop',
    'Thế Giới Di Động',
    'Nguyễn Kim',
  ];

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    _nameCtrl = TextEditingController(text: d.productName);
    _serialCtrl = TextEditingController(text: d.serialNumber);
    _sellerCtrl = TextEditingController(text: d.seller);
    _notesCtrl = TextEditingController();
    _selectedCategory = d.category;
    _purchaseDate = d.purchaseDate ?? DateTime.now();
    _warrantyMonths = d.warrantyMonths ?? 12;
    // Per business rules: if warranty duration was estimated by AI, user MUST confirm explicitly.
    _userConfirmedEstimatedWarranty = !d.isWarrantyEstimated;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _serialCtrl.dispose();
    _sellerCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  DateTime get _computedEndDate =>
      Product.calculateEndDate(_purchaseDate ?? DateTime.now(), _warrantyMonths);

  Future<void> _pickPurchaseDate() async {
    final now = DateTime.now();
    final initial = _purchaseDate ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(2015),
      lastDate: now,
      helpText: 'Chọn ngày mua thiết bị',
    );
    if (picked != null) {
      setState(() => _purchaseDate = picked);
    }
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;

    if (_purchaseDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn ngày mua hợp lệ.')),
      );
      return;
    }

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    if (_purchaseDate!.isAfter(tomorrow)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ngày mua không hợp lệ (không thể ở tương lai).'),
        ),
      );
      return;
    }

    if (!_userConfirmedEstimatedWarranty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng tích xác nhận thời hạn bảo hành trước khi lưu chính thức.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      const uuid = Uuid();
      final productId = uuid.v4();
      final now = DateTime.now();

      final validImages = widget.draft.capturedImages
          .where((img) => img.filePath.isNotEmpty)
          .toList();

      final product = Product(
        id: productId,
        name: _nameCtrl.text.trim(),
        category: _selectedCategory,
        purchaseDate: _purchaseDate!,
        warrantyMonths: _warrantyMonths,
        warrantyEndDate: _computedEndDate,
        serialNumber: _serialCtrl.text.trim().toUpperCase(),
        seller: _sellerCtrl.text.trim(),
        imagePath: validImages.isNotEmpty ? validImages.first.filePath : null,
        notes: _notesCtrl.text.trim(),
        isWarrantyConfirmed: true,
        createdAt: now,
      );

      final documents = validImages
          .map(
            (img) => WarrantyDocument(
              id: uuid.v4(),
              productId: productId,
              type: img.type,
              filePath: img.filePath,
              createdAt: now,
            ),
          )
          .toList();

      await ref
          .read(productsProvider.notifier)
          .addProduct(product, documents: documents);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã lưu "${product.name}" và cài đặt nhắc hạn bảo hành!'),
        ),
      );

      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => DeviceDetailScreen(productId: product.id),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lưu hồ sơ thất bại: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final validImages =
        draft.capturedImages.where((e) => e.filePath.isNotEmpty).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Xác nhận thông tin OCR'),
        actions: [
          if (draft.rawText.isNotEmpty)
            IconButton(
              tooltip: 'Xem văn bản OCR gốc',
              onPressed: () => _showRawTextDialog(draft.rawText),
              icon: const Icon(Icons.text_snippet_outlined),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            // Status / Warning Banner
            _buildStatusBanner(draft),
            const SizedBox(height: 14),

            // Original Evidence Images Strip
            if (validImages.isNotEmpty) ...[
              const Text(
                'Chứng từ gốc (chạm để đối chiếu)',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: validImages.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final item = validImages[index];
                    return GestureDetector(
                      onTap: () => ImagePreviewDialog.show(
                        context,
                        filePath: item.filePath,
                        title: item.type,
                      ),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              File(item.filePath),
                              width: 92,
                              height: 92,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            left: 4,
                            right: 4,
                            bottom: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item.type,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Field 1: Product Name
            _FieldHeader(
              label: 'Tên sản phẩm *',
              confidence: draft.nameConfidence,
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'VD: MacBook Pro 14" (M3)',
                prefixIcon: Icon(Icons.devices_rounded),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Vui lòng nhập tên sản phẩm';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Field 2: Category quick chips
            const Text(
              'Phân loại thiết bị',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: ProductCategories.all.map((cat) {
                final selected = cat == _selectedCategory;
                return ChoiceChip(
                  avatar: Icon(
                    ProductCategories.iconFor(cat),
                    size: 16,
                    color: selected ? AppColors.primary : AppColors.textSecondary,
                  ),
                  label: Text(cat),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Field 3: Purchase Date
            _FieldHeader(
              label: 'Ngày mua *',
              confidence: draft.purchaseDateConfidence,
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: _pickPurchaseDate,
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.calendar_today_rounded),
                  suffixIcon: Icon(Icons.edit_calendar_rounded),
                ),
                child: Text(
                  _purchaseDate != null
                      ? _dateFmt.format(_purchaseDate!)
                      : 'Chọn ngày mua',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Field 4: Warranty Duration (Quick Chips + Computed End Date)
            _FieldHeader(
              label: 'Thời hạn bảo hành *',
              confidence: draft.warrantyMonthsConfidence,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _quickMonths.map((m) {
                final selected = m == _warrantyMonths;
                return ChoiceChip(
                  label: Text('$m tháng'),
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      _warrantyMonths = m;
                      _userConfirmedEstimatedWarranty = true;
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.event_available_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Hạn bảo hành đến: ${_dateFmt.format(_computedEndDate)}',
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Mandatory confirmation checkbox when AI estimated duration
            if (draft.isWarrantyEstimated) ...[
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: CheckboxListTile(
                  value: _userConfirmedEstimatedWarranty,
                  onChanged: (val) {
                    setState(
                      () => _userConfirmedEstimatedWarranty = val ?? false,
                    );
                  },
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    'Xác nhận thời hạn bảo hành',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Hóa đơn không ghi rõ thời hạn; cần bạn xác nhận trước khi coi là chính thức.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),

            // Field 5: Serial Number (Optional if missing, no rigid form friction)
            _FieldHeader(
              label: 'Số seri / IMEI (có thể bổ sung sau)',
              confidence: draft.serialConfidence,
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _serialCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                hintText: 'VD: C02YM4K8MD6R',
                prefixIcon: Icon(Icons.qr_code_2_rounded),
              ),
            ),
            const SizedBox(height: 16),

            // Field 6: Seller / Store
            _FieldHeader(
              label: 'Cửa hàng / Nơi bán',
              confidence: draft.sellerConfidence,
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _sellerCtrl,
              decoration: const InputDecoration(
                hintText: 'VD: Điện máy X, CellphoneS, FPT Shop...',
                prefixIcon: Icon(Icons.storefront_rounded),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: _quickStores
                  .map(
                    (store) => ActionChip(
                      label: Text(store, style: const TextStyle(fontSize: 12)),
                      onPressed: () {
                        setState(() => _sellerCtrl.text = store);
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),

            // Notes
            const Text(
              'Ghi chú thêm',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'VD: Bảo hành chính hãng 1 đổi 1, kèm hộp phụ kiện...',
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _isSaving
                    ? null
                    : () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute<void>(
                            builder: (_) => const ScanCameraScreen(),
                          ),
                        );
                      },
                icon: const Icon(Icons.camera_alt_outlined, size: 18),
                label: const Text('Chụp lại'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveProduct,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded, size: 20),
                  label: Text(_isSaving ? 'Đang lưu...' : 'Xác nhận & Lưu hồ sơ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBanner(OcrDraft draft) {
    final isError = draft.isBlurryOrUnreadable;
    final hasWarnings = draft.warnings.isNotEmpty;

    final Color bg = isError
        ? AppColors.dangerSoft
        : hasWarnings
            ? AppColors.warningSoft
            : AppColors.successSoft;
    final Color fg = isError
        ? AppColors.danger
        : hasWarnings
            ? AppColors.warning
            : AppColors.success;
    final IconData icon = isError
        ? Icons.blur_on_rounded
        : hasWarnings
            ? Icons.info_outline_rounded
            : Icons.check_circle_rounded;
    final String title = isError
        ? 'OCR gặp khó khăn — ảnh mờ hoặc ít chữ'
        : hasWarnings
            ? 'Đã trích xuất bản nháp — cần duyệt nhanh'
            : 'Nhận diện thành công! Kiểm tra nhanh rồi lưu';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: fg, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          if (draft.warnings.isNotEmpty) ...[
            const SizedBox(height: 6),
            ...draft.warnings.map(
              (w) => Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '• $w',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textPrimary,
                    height: 1.35,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showRawTextDialog(String rawText) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Văn bản OCR nhận diện được'),
        content: SingleChildScrollView(
          child: SelectableText(
            rawText,
            style: const TextStyle(fontSize: 13.5, height: 1.45),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }
}

class _FieldHeader extends StatelessWidget {
  const _FieldHeader({
    required this.label,
    required this.confidence,
  });

  final String label;
  final FieldConfidence confidence;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        ConfidenceBadge(confidence: confidence),
      ],
    );
  }
}
