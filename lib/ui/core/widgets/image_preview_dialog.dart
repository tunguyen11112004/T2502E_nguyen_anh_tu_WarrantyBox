import 'dart:io';

import 'package:material_ui/material_ui.dart';

class ImagePreviewDialog extends StatelessWidget {
  const ImagePreviewDialog({
    super.key,
    required this.filePath,
    this.title = 'Chứng từ gốc',
  });

  final String filePath;
  final String title;

  static Future<void> show(
    BuildContext context, {
    required String filePath,
    String title = 'Chứng từ gốc',
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ImagePreviewDialog(filePath: filePath, title: title),
    );
  }

  @override
  Widget build(BuildContext context) {
    final file = File(filePath);
    final exists = filePath.isNotEmpty && file.existsSync();

    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.72,
            ),
            child: exists
                ? InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: Image.file(file, fit: BoxFit.contain),
                  )
                : const Padding(
                    padding: EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white54,
                          size: 56,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Không tìm thấy tệp ảnh gốc trên thiết bị.',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
