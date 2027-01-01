import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../domain/models/product.dart';
import '../../../providers/warranty_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state_view.dart';
import '../../core/widgets/status_badge.dart';
import '../detail/device_detail_screen.dart';
import '../scan/scan_camera_screen.dart';

class DeviceListScreen extends ConsumerStatefulWidget {
  const DeviceListScreen({super.key});

  @override
  ConsumerState<DeviceListScreen> createState() => _DeviceListScreenState();
}

class _DeviceListScreenState extends ConsumerState<DeviceListScreen> {
  final _searchCtrl = TextEditingController();
  final _dateFmt = DateFormat('dd/MM/yyyy');
  String _query = '';
  String? _selectedCategory;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    final statusFilter = ref.watch(deviceStatusFilterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Danh sách thiết bị'),
        actions: [
          if (statusFilter != null ||
              _selectedCategory != null ||
              _query.isNotEmpty)
            TextButton(
              onPressed: () {
                setState(() {
                  _query = '';
                  _searchCtrl.clear();
                  _selectedCategory = null;
                });
                ref.read(deviceStatusFilterProvider.notifier).setFilter(null);
              },
              child: const Text('Xóa lọc'),
            ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Tìm theo tên, số seri hoặc cửa hàng...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),

          // Status Filter Chips
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _buildStatusChip(
                  label: 'Tất cả',
                  selected: statusFilter == null,
                  onTap: () => ref
                      .read(deviceStatusFilterProvider.notifier)
                      .setFilter(null),
                ),
                const SizedBox(width: 8),
                ...WarrantyStatus.values.map(
                  (status) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildStatusChip(
                      label: status.label,
                      selected: statusFilter == status,
                      onTap: () => ref
                          .read(deviceStatusFilterProvider.notifier)
                          .setFilter(status),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Category Filter Chips
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: const Text('Mọi phân loại'),
                    selected: _selectedCategory == null,
                    onSelected: (_) => setState(() => _selectedCategory = null),
                  ),
                ),
                ...ProductCategories.all.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(cat),
                      selected: _selectedCategory == cat,
                      onSelected: (sel) => setState(
                        () => _selectedCategory = sel ? cat : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Product List
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => EmptyStateView(
                icon: Icons.error_outline_rounded,
                title: 'Lỗi tải danh sách',
                subtitle: '$err',
                actionLabel: 'Thử lại',
                onAction: () => ref.read(productsProvider.notifier).refresh(),
              ),
              data: (products) {
                final filtered = products.where((p) {
                  if (statusFilter != null && p.status != statusFilter) {
                    return false;
                  }
                  if (_selectedCategory != null &&
                      p.category != _selectedCategory) {
                    return false;
                  }
                  if (_query.isNotEmpty) {
                    final haystack =
                        '${p.name} ${p.serialNumber} ${p.seller} ${p.category}'
                            .toLowerCase();
                    if (!haystack.contains(_query)) return false;
                  }
                  return true;
                }).toList();

                if (products.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.inventory_2_outlined,
                    title: 'Ví bảo hành đang trống',
                    subtitle:
                        'Hãy quét hóa đơn hoặc phiếu bảo hành để thêm thiết bị đầu tiên.',
                    actionLabel: 'Quét hóa đơn ngay',
                    onAction: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ScanCameraScreen(),
                        ),
                      );
                    },
                  );
                }

                if (filtered.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.search_off_rounded,
                    title: 'Không tìm thấy thiết bị phù hợp',
                    subtitle:
                        'Thử thay đổi từ khóa tìm kiếm hoặc xóa bộ lọc trạng thái/phân loại.',
                    actionLabel: 'Quét thêm thiết bị',
                    onAction: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ScanCameraScreen(),
                        ),
                      );
                    },
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => ref.read(productsProvider.notifier).refresh(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final product = filtered[index];
                      return Card(
                        child: InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    DeviceDetailScreen(productId: product.id),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(18),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: AppColors.primarySoft,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    ProductCategories.iconFor(product.category),
                                    color: AppColors.primary,
                                    size: 25,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        product.name,
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${product.category} • Hết hạn ${_dateFmt.format(product.warrantyEndDate)}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          WarrantyStatusBadge(
                                            status: product.status,
                                            customLabel:
                                                product.remainingLabel(),
                                            compact: true,
                                          ),
                                          if (product.serialNumber.isNotEmpty)
                                            Text(
                                              'S/N: ${product.serialNumber}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textSecondary,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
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
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.primary,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
    );
  }
}
