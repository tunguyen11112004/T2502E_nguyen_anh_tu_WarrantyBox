import 'dart:io';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../data/services/ocr_service.dart';
import '../../../domain/models/document.dart';
import '../../../domain/models/ocr_draft.dart';
import '../../core/theme/app_theme.dart';
import '../ocr_confirm/ocr_confirm_screen.dart';

class ScanCameraScreen extends StatefulWidget {
  const ScanCameraScreen({super.key});

  @override
  State<ScanCameraScreen> createState() => _ScanCameraScreenState();
}

class _ScanCameraScreenState extends State<ScanCameraScreen> {
  CameraController? _controller;
  bool _isInitializing = true;
  bool _permissionDenied = false;
  String? _cameraError;
  bool _flashOn = false;
  bool _isProcessingOcr = false;

  String _selectedDocType = DocumentType.invoice;
  final List<CapturedImageItem> _capturedImages = [];
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    setState(() {
      _isInitializing = true;
      _permissionDenied = false;
      _cameraError = null;
    });

    try {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (!mounted) return;
        setState(() {
          _permissionDenied = true;
          _isInitializing = false;
        });
        return;
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _cameraError = 'Không tìm thấy camera trên thiết bị này.';
          _isInitializing = false;
        });
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _isInitializing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cameraError = 'Không thể khởi động camera: $e';
        _isInitializing = false;
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      final next = !_flashOn;
      await controller.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      setState(() => _flashOn = next);
    } catch (_) {}
  }

  Future<void> _capturePhoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.isTakingPicture) {
      return;
    }

    try {
      final file = await controller.takePicture();
      if (!mounted) return;
      setState(() {
        _capturedImages.add(
          CapturedImageItem(filePath: file.path, type: _selectedDocType),
        );
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Chụp ảnh thất bại: $e')),
      );
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final picked = await _picker.pickMultiImage(imageQuality: 90);
      if (picked.isEmpty || !mounted) return;
      setState(() {
        for (final file in picked) {
          _capturedImages.add(
            CapturedImageItem(filePath: file.path, type: _selectedDocType),
          );
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể mở thư viện ảnh: $e')),
      );
    }
  }

  Future<void> _runOcrAndContinue() async {
    if (_capturedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chụp hoặc chọn ít nhất 1 ảnh hóa đơn/phiếu bảo hành.'),
        ),
      );
      return;
    }

    setState(() => _isProcessingOcr = true);
    try {
      final draft = await OcrService.instance.recognizeImages(
        List<CapturedImageItem>.from(_capturedImages),
      );
      if (!mounted) return;
      setState(() => _isProcessingOcr = false);
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => OcrConfirmScreen(draft: draft),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessingOcr = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'OCR gặp sự cố ($e). Chuyển sang nhập nhanh kèm ảnh gốc.',
          ),
        ),
      );
      final fallbackDraft = OcrDraft(
        rawText: '',
        capturedImages: List<CapturedImageItem>.from(_capturedImages),
        isBlurryOrUnreadable: true,
        warnings: const [
          'Không thể chạy nhận diện tự động trên ảnh này. Ảnh gốc đã được đính kèm, bạn có thể điền nhanh thông tin.',
        ],
      );
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => OcrConfirmScreen(draft: fallbackDraft),
        ),
      );
    }
  }

  Future<void> _openDemoDraft({bool simulateBlurry = false}) async {
    setState(() => _isProcessingOcr = true);
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    final draft = OcrService.instance.createSampleDraft(
      simulateBlurry: simulateBlurry,
    );
    setState(() => _isProcessingOcr = false);
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OcrConfirmScreen(draft: draft),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Quét hóa đơn / Bảo hành',
          style: TextStyle(color: Colors.white, fontSize: 17),
        ),
        actions: [
          if (_controller != null && _controller!.value.isInitialized)
            IconButton(
              tooltip: 'Bật/tắt đèn flash',
              onPressed: _toggleFlash,
              icon: Icon(
                _flashOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                color: _flashOn ? Colors.amber : Colors.white,
              ),
            ),
          PopupMenuButton<String>(
            tooltip: 'Chế độ thử nghiệm (Emulator)',
            icon: const Icon(Icons.auto_awesome_rounded, color: Colors.white),
            onSelected: (value) {
              if (value == 'demo_ok') {
                _openDemoDraft(simulateBlurry: false);
              } else if (value == 'demo_blur') {
                _openDemoDraft(simulateBlurry: true);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'demo_ok',
                child: Row(
                  children: [
                    Icon(Icons.receipt_long_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('Dùng hóa đơn mẫu (Demo)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'demo_blur',
                child: Row(
                  children: [
                    Icon(Icons.blur_on_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('Giả lập ảnh mờ / OCR lỗi'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Document Type Selector
              SizedBox(
                height: 46,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  scrollDirection: Axis.horizontal,
                  itemCount: DocumentType.all.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final type = DocumentType.all[index];
                    final selected = type == _selectedDocType;
                    return ChoiceChip(
                      label: Text(type),
                      selected: selected,
                      selectedColor: AppColors.primary,
                      backgroundColor: Colors.white12,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _selectedDocType = type),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),

              // Camera Viewport or Permission / Error Fallback
              Expanded(
                child: _buildCameraBody(),
              ),

              // Captured multi-page strip
              if (_capturedImages.isNotEmpty)
                Container(
                  height: 84,
                  color: const Color(0xFF111827),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _capturedImages.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final item = _capturedImages[index];
                            return Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                    File(item.filePath),
                                    width: 64,
                                    height: 68,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  top: 2,
                                  right: 2,
                                  child: GestureDetector(
                                    onTap: () {
                                      setState(
                                        () => _capturedImages.removeAt(index),
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: const BoxDecoration(
                                        color: Colors.black87,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.icon(
                        onPressed: _runOcrAndContinue,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                        label: Text('Quét (${_capturedImages.length})'),
                      ),
                    ],
                  ),
                ),

              // Bottom Camera Controls
              SafeArea(
                top: false,
                child: Container(
                  color: Colors.black,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 18,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Gallery button
                      IconButton.filledTonal(
                        onPressed: _pickFromGallery,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white12,
                          foregroundColor: Colors.white,
                          fixedSize: const Size(52, 52),
                        ),
                        tooltip: 'Chọn ảnh từ thư viện',
                        icon: const Icon(Icons.photo_library_outlined),
                      ),

                      // Main Shutter button
                      GestureDetector(
                        onTap: _controller != null &&
                                _controller!.value.isInitialized
                            ? _capturePhoto
                            : _pickFromGallery,
                        child: Container(
                          width: 74,
                          height: 74,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3.5),
                          ),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.camera_alt_rounded,
                              color: AppColors.primary,
                              size: 30,
                            ),
                          ),
                        ),
                      ),

                      // Quick Demo button (super handy on Android Emulator)
                      IconButton.filledTonal(
                        onPressed: () => _openDemoDraft(simulateBlurry: false),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.primary.withValues(alpha: 0.25),
                          foregroundColor: Colors.white,
                          fixedSize: const Size(52, 52),
                        ),
                        tooltip: 'Dùng hóa đơn mẫu (Demo)',
                        icon: const Icon(Icons.receipt_long_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // OCR Processing Overlay
          if (_isProcessingOcr)
            Container(
              color: Colors.black.withValues(alpha: 0.72),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      'AI/OCR đang trích xuất thông tin...',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Đang nhận diện sản phẩm, ngày mua, thời hạn & seri',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCameraBody() {
    if (_isInitializing) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 12),
            Text(
              'Đang mở camera...',
              style: TextStyle(color: Colors.white70),
            ),
          ],
        ),
      );
    }

    if (_permissionDenied) {
      return _buildFallbackPanel(
        icon: Icons.no_photography_rounded,
        title: 'Quyền truy cập Camera bị từ chối',
        description:
            'WarrantyBox cần quyền Camera để chụp hóa đơn và phiếu bảo hành. Bạn có thể cấp quyền trong Cài đặt, hoặc chọn ảnh có sẵn từ thư viện.',
        primaryLabel: 'Mở Cài đặt',
        onPrimary: () async {
          await openAppSettings();
        },
        secondaryLabel: 'Chọn ảnh từ thư viện',
        onSecondary: _pickFromGallery,
      );
    }

    if (_cameraError != null || _controller == null) {
      return _buildFallbackPanel(
        icon: Icons.camera_alt_outlined,
        title: 'Không thể khởi động Camera',
        description:
            '${_cameraError ?? 'Camera không khả dụng.'}\nBạn vẫn có thể chọn ảnh hóa đơn từ thư viện hoặc dùng hóa đơn mẫu để trải nghiệm OCR.',
        primaryLabel: 'Dùng hóa đơn mẫu (Demo)',
        onPrimary: () => _openDemoDraft(simulateBlurry: false),
        secondaryLabel: 'Chọn ảnh từ thư viện',
        onSecondary: _pickFromGallery,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: CameraPreview(_controller!),
        ),
        // Receipt alignment frame overlay
        IgnorePointer(
          child: Center(
            child: Container(
              width: MediaQuery.of(context).size.width * 0.82,
              height: MediaQuery.of(context).size.height * 0.48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.85),
                  width: 2,
                ),
              ),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Đặt hóa đơn / phiếu bảo hành gọn trong khung',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFallbackPanel({
    required IconData icon,
    required String title,
    required String description,
    required String primaryLabel,
    required VoidCallback onPrimary,
    required String secondaryLabel,
    required VoidCallback onSecondary,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: Colors.amberAccent),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onPrimary,
                  child: Text(primaryLabel),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onSecondary,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white30),
                  ),
                  child: Text(secondaryLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
