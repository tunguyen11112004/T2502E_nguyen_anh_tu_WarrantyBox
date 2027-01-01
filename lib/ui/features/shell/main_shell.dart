import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/warranty_providers.dart';
import '../../core/theme/app_theme.dart';
import '../claim/warranty_claim_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../devices/device_list_screen.dart';
import '../scan/scan_camera_screen.dart';

class MainShell extends ConsumerWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedTab = ref.watch(selectedTabProvider);

    const pages = [
      DashboardScreen(),
      DeviceListScreen(),
      WarrantyClaimScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: selectedTab,
        children: pages,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ScanCameraScreen(),
            ),
          );
        },
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 3,
        icon: const Icon(Icons.camera_alt_rounded),
        label: const Text(
          'Quét hóa đơn',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primarySoft,
        onDestinationSelected: (index) {
          if (index == 1) {
            ref.read(deviceStatusFilterProvider.notifier).setFilter(null);
          }
          ref.read(selectedTabProvider.notifier).select(index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded, color: AppColors.primary),
            label: 'Trang chủ',
          ),
          NavigationDestination(
            icon: Icon(Icons.devices_other_outlined),
            selectedIcon: Icon(Icons.devices_rounded, color: AppColors.primary),
            label: 'Thiết bị',
          ),
          NavigationDestination(
            icon: Icon(Icons.support_agent_outlined),
            selectedIcon:
                Icon(Icons.support_agent_rounded, color: AppColors.primary),
            label: 'Yêu cầu BH',
          ),
        ],
      ),
    );
  }
}
