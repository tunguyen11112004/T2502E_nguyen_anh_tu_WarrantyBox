import 'package:material_ui/material_ui.dart';

import 'ui/core/theme/app_theme.dart';
import 'ui/features/shell/main_shell.dart';

class WarrantyBoxApp extends StatelessWidget {
  const WarrantyBoxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WarrantyBox',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const MainShell(),
    );
  }
}
