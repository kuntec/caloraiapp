import 'dart:io';
import 'package:calorai/services/analytics_service.dart';
import 'package:calorai/services/free_generations.dart';
import 'package:calorai/screens/v3/widgets/free_tries_badge.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/food_scan_service.dart';
import '../models/food_scan_model.dart';
import 'food_scan_history_screen.dart';
import 'food_scan_result_screen.dart';

const _v3Green = Color(0xFF00834A);
const _v3Ink = Color(0xFF101116);
const _v3Muted = Color(0xFF62708E);
const _v3Fill = Color(0xFFECEFE8);

class FoodScanHomeScreen extends StatefulWidget {
  final String userId;
  const FoodScanHomeScreen({super.key, required this.userId});

  @override
  State<FoodScanHomeScreen> createState() => _FoodScanHomeScreenState();
}

class _FoodScanHomeScreenState extends State<FoodScanHomeScreen> {
  final FoodScanService _service = FoodScanService();
  final ImagePicker _picker = ImagePicker();

  bool _isLoading = false;
  bool _loadingHistory = false;
  List<FoodScanModel> _recentScans = [];
  int _modeIndex = 0; // 0 = Photo, 1 = Upload
  File? _capturedImage;

  @override
  void initState() {
    super.initState();
    _loadRecentScans();
    AnalyticsService.foodScanOpened();
  }

  Future<void> _loadRecentScans() async {
    setState(() => _loadingHistory = true);
    try {
      final scans = await _service.getHistory(widget.userId);
      if (mounted) setState(() => _recentScans = scans.take(2).toList());
    } catch (_) {}
    if (mounted) setState(() => _loadingHistory = false);
  }

  Future<void> _showCameraPermissionDialog() async {
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Camera Access Required'),
        content: const Text(
          'CalorAI needs camera access to scan your food and estimate nutrition.\n\n'
          'Please go to Settings → CalorAI → Camera and enable access.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Not Now'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            style: TextButton.styleFrom(foregroundColor: _v3Green),
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndAnalyze(ImageSource source) async {
    if (source == ImageSource.camera) {
      final status = await Permission.camera.status;
      if (status.isPermanentlyDenied) {
        await _showCameraPermissionDialog();
        return;
      }
      if (status.isDenied) {
        final result = await Permission.camera.request();
        if (!result.isGranted) {
          if (result.isPermanentlyDenied && mounted) {
            await _showCameraPermissionDialog();
          }
          return;
        }
      }
    }

    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 85);
      if (picked == null) return;

      setState(() { _isLoading = true; _capturedImage = File(picked.path); });

      final result = await _service.analyzeFood(
        userId: widget.userId,
        imageFile: File(picked.path),
      );

      if (!mounted) return;

      AnalyticsService.foodScanCompleted(
        itemsFound: result.detectedItems.length,
        totalCalories: result.totalCalories.round(),
      );
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FoodScanResultScreen(userId: widget.userId, scan: result),
        ),
      ).then((_) => _loadRecentScans());
    } on FreeLimitReached {
      // The free scans are used up: the paywall opens.
      if (mounted) await FreeGenerations.showPaywall(context);
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().toLowerCase();
      final friendly = msg.contains('permission') || msg.contains('denied')
          ? 'Camera access was denied. Please enable it in Settings.'
          : 'Could not process the image. Please try again.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendly)));
    } finally {
      if (mounted) setState(() { _isLoading = false; _capturedImage = null; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: _v3Ink, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Scan Your Meal',
          style: TextStyle(
            color: _v3Ink,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: [
          // How many free scans are left (the PRO lock when none).
          const Center(child: FreeTriesBadge(feature: FreeGenerations.foodScan)),
          IconButton(
            icon: const Icon(Icons.info_outline, color: _v3Ink, size: 22),
            onPressed: () => showDialog(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('About AI Food Scan'),
                content: const Text(
                  'Take a photo of your meal and our AI will estimate the calories, protein, carbs, and fats automatically.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Got it'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Subtitle
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Center(
                child: Text(
                  'Take a photo or upload an image to estimate\ncalories, protein, carbs, and fats.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _v3Muted, fontSize: 14, height: 1.5),
                ),
              ),
            ),

            // ── Scan viewfinder ───────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GestureDetector(
                onTap: _isLoading
                    ? null
                    : () => _pickAndAnalyze(
                          _modeIndex == 0
                              ? ImageSource.camera
                              : ImageSource.gallery,
                        ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    height: 260,
                    child: Stack(
                      children: [
                        // ── Background: captured photo OR dark fill ──────
                        Positioned.fill(
                          child: _isLoading && _capturedImage != null
                              ? Image.file(_capturedImage!, fit: BoxFit.cover)
                              : Container(color: const Color(0xFF1A1A2E)),
                        ),

                        // ── Dark overlay during analysis ─────────────────
                        if (_isLoading)
                          Positioned.fill(
                            child: Container(
                              color: Colors.black.withOpacity(0.52),
                            ),
                          ),

                        // ── Loading content (above the bottom bar) ───────
                        if (_isLoading)
                          Positioned(
                            top: 0, left: 0, right: 0, bottom: 64,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Image.asset(
                                  'assets/images/Capture.gif',
                                  height: 110,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Analyzing your meal...',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // ── Idle placeholder (above the bottom bar) ──────
                        if (!_isLoading)
                          Positioned(
                            top: 0, left: 0, right: 0, bottom: 64,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.camera_alt_outlined,
                                    color: Colors.white.withOpacity(0.25),
                                    size: 60),
                                const SizedBox(height: 10),
                                Text(
                                  _modeIndex == 0
                                      ? 'Tap to take a photo'
                                      : 'Tap to upload a photo',
                                  style: TextStyle(
                                      color: Colors.white.withOpacity(0.45),
                                      fontSize: 14),
                                ),
                              ],
                            ),
                          ),

                        // ── Corner brackets (hide while analysing) ───────
                        if (!_isLoading) ...[
                          _ScanCorner(top: 16, left: 16),
                          _ScanCorner(top: 16, right: 16, flipH: true),
                          _ScanCorner(bottom: 68, left: 16, flipV: true),
                          _ScanCorner(bottom: 68, right: 16, flipH: true, flipV: true),
                        ],

                        // ── Bottom control bar ───────────────────────────
                        Positioned(
                          bottom: 0, left: 0, right: 0,
                          child: Container(
                            height: 64,
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.35),
                              borderRadius: const BorderRadius.vertical(
                                  bottom: Radius.circular(20)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                // Gallery
                                GestureDetector(
                                  onTap: _isLoading
                                      ? null
                                      : () => _pickAndAnalyze(ImageSource.gallery),
                                  child: _CircleBtn(
                                    icon: Icons.photo_library_outlined,
                                    size: 42,
                                  ),
                                ),
                                // Capture
                                GestureDetector(
                                  onTap: _isLoading
                                      ? null
                                      : () => _pickAndAnalyze(ImageSource.camera),
                                  child: Container(
                                    width: 54,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      color: _isLoading
                                          ? Colors.white.withOpacity(0.3)
                                          : _v3Green,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.camera_alt,
                                        color: Colors.white, size: 26),
                                  ),
                                ),
                                // Flip (decorative)
                                _CircleBtn(
                                    icon: Icons.flip_camera_ios_outlined, size: 42),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // ── Photo / Upload toggle ─────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F0F0),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  children: [
                    _ToggleTab(
                        label: 'Photo',
                        active: _modeIndex == 0,
                        onTap: () => setState(() => _modeIndex = 0)),
                    _ToggleTab(
                        label: 'Upload',
                        active: _modeIndex == 1,
                        onTap: () => setState(() => _modeIndex = 1)),
                  ],
                ),
              ),
            ),


            const SizedBox(height: 20),

            // ── Recent Scans ──────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recent Scans',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: _v3Ink,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            FoodScanHistoryScreen(userId: widget.userId),
                      ),
                    ).then((_) => _loadRecentScans()),
                    child: const Text(
                      'See All',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFFF6B00),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            if (_loadingHistory)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(
                      color: _v3Green, strokeWidth: 2),
                ),
              )
            else if (_recentScans.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                child: Center(
                  child: Text(
                    'No scans yet. Take your first scan!',
                    style: TextStyle(color: _v3Muted, fontSize: 14),
                  ),
                ),
              )
            else
              ..._recentScans.map((scan) => _RecentScanRow(
                    scan: scan,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FoodScanResultScreen(
                            userId: widget.userId, scan: scan),
                      ),
                    ).then((_) => _loadRecentScans()),
                  )),

            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}

// ── Corner scan bracket ───────────────────────────────────────────────────────
class _ScanCorner extends StatelessWidget {
  final double? top, bottom, left, right;
  final bool flipH, flipV;

  const _ScanCorner({
    this.top,
    this.bottom,
    this.left,
    this.right,
    this.flipH = false,
    this.flipV = false,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Transform.scale(
        scaleX: flipH ? -1 : 1,
        scaleY: flipV ? -1 : 1,
        child: CustomPaint(
          size: const Size(28, 28),
          painter: _BracketPainter(),
        ),
      ),
    );
  }
}

class _BracketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFF9800)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const r = 6.0;
    final path = Path()
      ..moveTo(size.width, 0)
      ..lineTo(r, 0)
      ..arcToPoint(const Offset(0, r),
          radius: const Radius.circular(r), clockwise: true)
      ..lineTo(0, size.height);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_) => false;
}

// ── Small circular icon button ────────────────────────────────────────────────
class _CircleBtn extends StatelessWidget {
  final IconData icon;
  final double size;

  const _CircleBtn({required this.icon, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white30),
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.5),
    );
  }
}

// ── Photo / Upload toggle tab ─────────────────────────────────────────────────
class _ToggleTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ToggleTab(
      {required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: active ? _v3Green : Colors.transparent,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : const Color(0xFF888888),
                fontWeight:
                    active ? FontWeight.w700 : FontWeight.w500,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Recent scan list row ──────────────────────────────────────────────────────
class _RecentScanRow extends StatelessWidget {
  final FoodScanModel scan;
  final VoidCallback onTap;

  const _RecentScanRow({required this.scan, required this.onTap});

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final scanDay = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(scanDay).inDays;
    final hour = dt.hour;
    final min = dt.minute.toString().padLeft(2, '0');
    final ampm = hour < 12 ? 'AM' : 'PM';
    final h = (hour % 12 == 0 ? 12 : hour % 12).toString().padLeft(2, '0');
    final timeStr = '$h:$min $ampm';
    if (diff == 0) return 'Today, $timeStr';
    if (diff == 1) return 'Yesterday, $timeStr';
    return '${dt.day}/${dt.month}, $timeStr';
  }

  @override
  Widget build(BuildContext context) {
    final itemName = scan.detectedItems.isNotEmpty
        ? scan.detectedItems.take(2).map((e) => e.name).join(' + ')
        : 'Food Scan';

    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: scan.imageUrl.isNotEmpty
                  ? Image.network(
                      scan.imageUrl,
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _Placeholder(),
                    )
                  : _Placeholder(),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    itemName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: _v3Ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatDate(scan.createdAt),
                    style: const TextStyle(color: _v3Muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            Text(
              '${scan.totalCalories.toStringAsFixed(0)} kcal',
              style: const TextStyle(
                color: Color(0xFFFF6B00),
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: const BoxDecoration(color: _v3Fill),
      child: const Icon(Icons.fastfood_outlined, color: _v3Muted, size: 28),
    );
  }
}
