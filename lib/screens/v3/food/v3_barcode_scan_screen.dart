import 'package:calorai/services/free_generations.dart';
import 'dart:convert';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calorai/services/challenge_tracker.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Barcode Scan Screen
// ─────────────────────────────────────────────────────────────────────────────
class V3BarcodeScanScreen extends StatefulWidget {
  final String mealType;
  final String date; // yyyy-MM-dd
  final VoidCallback? onLogged;

  const V3BarcodeScanScreen({
    super.key,
    required this.mealType,
    required this.date,
    this.onLogged,
  });

  @override
  State<V3BarcodeScanScreen> createState() => _V3BarcodeScanScreenState();
}

class _V3BarcodeScanScreenState extends State<V3BarcodeScanScreen> {
  final MobileScannerController _scannerCtrl = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
  );

  bool _processing = false; // true while fetching product info
  bool _detected = false;   // true once a code is scanned (prevents re-scan)

  @override
  void dispose() {
    _scannerCtrl.dispose();
    super.dispose();
  }

  // ── On barcode detected ───────────────────────────────────────────────────
  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_detected || _processing) return;
    final barcode = capture.barcodes.firstOrNull;
    if (barcode?.rawValue == null) return;

    final code = barcode!.rawValue!;
    setState(() { _detected = true; _processing = true; });
    _scannerCtrl.stop();

    _OffProduct? product;
    try {
      product = await _fetchProduct(code);
    } on FreeLimitReached {
      // The free barcode scans are used up: the paywall opens, then back to the list.
      if (!mounted) return;
      await FreeGenerations.showPaywall(context);
      if (mounted) Navigator.pop(context);
      return;
    }
    if (!mounted) return;

    setState(() => _processing = false);

    if (product == null) {
      // Product not found
      _showNotFoundSheet(code);
    } else {
      _showProductSheet(product);
    }
  }

  // ── Open Food Facts lookup ────────────────────────────────────────────────
  Future<_OffProduct?> _fetchProduct(String barcode) async {
    try {
      // Through our server (it asks Open Food Facts), so a free try can be counted.
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final res = await http.get(
        Uri.parse('${APIResource.BASE_URL}barcode/$barcode'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));
      if (FreeGenerations.isLimitResponse(res)) throw FreeLimitReached(FreeGenerations.barcode);
      if (res.statusCode != 200) return null;
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if ((body['status'] as int? ?? 0) != 1) return null;
      FreeGenerations.markUsed(FreeGenerations.barcode);
      final p = body['product'] as Map<String, dynamic>? ?? {};
      final n = p['nutriments'] as Map<String, dynamic>? ?? {};

      final name = (p['product_name'] as String? ?? '').trim();
      final brand = (p['brands'] as String? ?? '').trim();
      if (name.isEmpty) return null;

      return _OffProduct(
        barcode: barcode,
        name: name,
        brand: brand,
        imageUrl: p['image_front_thumb_url'] as String? ?? '',
        calPer100g: (n['energy-kcal_100g'] as num?)?.toDouble() ?? 0,
        proteinPer100g: (n['proteins_100g'] as num?)?.toDouble() ?? 0,
        carbsPer100g: (n['carbohydrates_100g'] as num?)?.toDouble() ?? 0,
        fatPer100g: (n['fat_100g'] as num?)?.toDouble() ?? 0,
        servingSize: (p['serving_quantity'] as num?)?.toDouble() ?? 100,
        servingLabel: p['serving_size'] as String? ?? '100g',
      );
    } on FreeLimitReached {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  // ── Log to backend (matches V3ManualFoodEntryScreen flow) ─────────────────
  Future<void> _logFood(_OffProduct product, int servings) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';

    final calories = (product.calPer100g * product.servingSize / 100 * servings).round();
    final protein  = (product.proteinPer100g * product.servingSize / 100 * servings);
    final carbs    = (product.carbsPer100g * product.servingSize / 100 * servings);
    final fat      = (product.fatPer100g * product.servingSize / 100 * servings);

    final fullName = product.brand.isNotEmpty
        ? '${product.name} (${product.brand})'
        : product.name;

    // 1 ── Create food entry
    final foodRes = await http.post(
      Uri.parse(APIResource.ADD_FOOD),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'name':        fullName,
        'source':      'barcode',
        'servingSize': product.servingSize,
        'servingUnit': 'g',
        'nutrients': {
          'calories':  calories,
          'protein_g': double.parse(protein.toStringAsFixed(1)),
          'carbs_g':   double.parse(carbs.toStringAsFixed(1)),
          'fats_g':    double.parse(fat.toStringAsFixed(1)),
        },
      }),
    ).timeout(const Duration(seconds: 12));

    if (foodRes.statusCode != 201 && foodRes.statusCode != 200) {
      throw Exception('Failed to create food (${foodRes.statusCode})');
    }

    final foodJson = jsonDecode(foodRes.body) as Map<String, dynamic>;
    final foodId = ((foodJson['food'] ?? foodJson) as Map<String, dynamic>)['_id'] as String? ?? '';

    // 2 ── Log it
    final logRes = await http.post(
      Uri.parse(APIResource.ADD_FOOD_LOG),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'foodId':   foodId,
        'mealType': widget.mealType,
        'servings': servings,
        'date':     widget.date,
        'time':     DateFormat('hh:mm a').format(DateTime.now()),
        'source':   'barcode',
      }),
    ).timeout(const Duration(seconds: 10));

    if (logRes.statusCode != 201 && logRes.statusCode != 200) {
      throw Exception('Failed to log food (${logRes.statusCode})');
    }
    ChallengeTracker.onFoodLogged();
  }

  // ── Bottom sheet: product found ───────────────────────────────────────────
  void _showProductSheet(_OffProduct product) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      builder: (_) => _ProductConfirmSheet(
        product: product,
        mealType: widget.mealType,
        onLog: (servings) async {
          Navigator.pop(context); // close sheet
          await _logFood(product, servings);
          widget.onLogged?.call();
          if (mounted) Navigator.pop(context); // close scanner
        },
        onRescan: () {
          Navigator.pop(context);
          setState(() { _detected = false; });
          _scannerCtrl.start();
        },
      ),
    );
  }

  // ── Bottom sheet: product not found ──────────────────────────────────────
  void _showNotFoundSheet(String barcode) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: v3White,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4,
              decoration: BoxDecoration(color: const Color(0xFFE0E0E0), borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 20),
            Container(
              width: 60, height: 60,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3E0),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.search_off_rounded, color: Color(0xFFE67E22), size: 30),
            ),
            const SizedBox(height: 16),
            const Text('Product Not Found',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: v3Ink)),
            const SizedBox(height: 8),
            Text(
              'No nutrition data found for barcode\n$barcode',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: v3Muted, height: 1.5),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  setState(() { _detected = false; });
                  _scannerCtrl.start();
                },
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                label: const Text('Scan Again', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: v3Green,
                  foregroundColor: v3White,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.pop(context); // close sheet
                  Navigator.pop(context); // close scanner
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: v3Muted,
                  side: const BorderSide(color: Color(0xFFDDE3D5)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Go Back', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    ).then((_) {
      // If dismissed by swiping down, allow rescan
      if (mounted && _detected) {
        setState(() => _detected = false);
        _scannerCtrl.start();
      }
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Scan Barcode',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
        ),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on_rounded),
            onPressed: () => _scannerCtrl.toggleTorch(),
            tooltip: 'Toggle flash',
          ),
        ],
      ),
      body: Stack(
        children: [
          // ── Camera ────────────────────────────────────────────────────────
          MobileScanner(
            controller: _scannerCtrl,
            onDetect: _onDetect,
          ),

          // ── Scan overlay ──────────────────────────────────────────────────
          _ScanOverlay(),

          // ── Loading indicator ─────────────────────────────────────────────
          if (_processing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: v3Green),
                    SizedBox(height: 16),
                    Text(
                      'Looking up product…',
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),

          // ── Bottom hint ───────────────────────────────────────────────────
          if (!_processing)
            Positioned(
              bottom: 48,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Point the camera at a product barcode',
                    style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Scan overlay — dark frame with a bright cutout rectangle
// ─────────────────────────────────────────────────────────────────────────────
class _ScanOverlay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    const cutW = 280.0;
    const cutH = 160.0;
    final cutTop = (size.height - cutH) / 2 - 40;
    final cutLeft = (size.width - cutW) / 2;

    return CustomPaint(
      size: Size(size.width, size.height),
      painter: _OverlayPainter(
        cutRect: Rect.fromLTWH(cutLeft, cutTop, cutW, cutH),
      ),
    );
  }
}

class _OverlayPainter extends CustomPainter {
  final Rect cutRect;
  const _OverlayPainter({required this.cutRect});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withOpacity(0.55);

    // Dark overlay minus the cutout
    final fullPath = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final holePath = Path()..addRRect(RRect.fromRectAndRadius(cutRect, const Radius.circular(12)));
    final clipped = Path.combine(PathOperation.difference, fullPath, holePath);
    canvas.drawPath(clipped, paint);

    // Corner brackets
    const cornerLen = 24.0;
    const cornerW = 3.0;
    final bracketPaint = Paint()
      ..color = v3Green
      ..strokeWidth = cornerW
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final r = cutRect;
    // Top-left
    canvas.drawLine(Offset(r.left, r.top + cornerLen), Offset(r.left, r.top), bracketPaint);
    canvas.drawLine(Offset(r.left, r.top), Offset(r.left + cornerLen, r.top), bracketPaint);
    // Top-right
    canvas.drawLine(Offset(r.right - cornerLen, r.top), Offset(r.right, r.top), bracketPaint);
    canvas.drawLine(Offset(r.right, r.top), Offset(r.right, r.top + cornerLen), bracketPaint);
    // Bottom-left
    canvas.drawLine(Offset(r.left, r.bottom - cornerLen), Offset(r.left, r.bottom), bracketPaint);
    canvas.drawLine(Offset(r.left, r.bottom), Offset(r.left + cornerLen, r.bottom), bracketPaint);
    // Bottom-right
    canvas.drawLine(Offset(r.right - cornerLen, r.bottom), Offset(r.right, r.bottom), bracketPaint);
    canvas.drawLine(Offset(r.right, r.bottom), Offset(r.right, r.bottom - cornerLen), bracketPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ─────────────────────────────────────────────────────────────────────────────
// Product data model (from Open Food Facts)
// ─────────────────────────────────────────────────────────────────────────────
class _OffProduct {
  final String barcode;
  final String name;
  final String brand;
  final String imageUrl;
  final double calPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final double servingSize;   // grams
  final String servingLabel;  // e.g. "30g (1 cup)"

  const _OffProduct({
    required this.barcode,
    required this.name,
    required this.brand,
    required this.imageUrl,
    required this.calPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    required this.servingSize,
    required this.servingLabel,
  });

  int caloriesForServings(int servings) =>
      (calPer100g * servingSize / 100 * servings).round();
  double proteinForServings(int servings) =>
      proteinPer100g * servingSize / 100 * servings;
  double carbsForServings(int servings) =>
      carbsPer100g * servingSize / 100 * servings;
  double fatForServings(int servings) =>
      fatPer100g * servingSize / 100 * servings;
}

// ─────────────────────────────────────────────────────────────────────────────
// Product confirmation bottom sheet
// ─────────────────────────────────────────────────────────────────────────────
class _ProductConfirmSheet extends StatefulWidget {
  final _OffProduct product;
  final String mealType;
  final Future<void> Function(int servings) onLog;
  final VoidCallback onRescan;

  const _ProductConfirmSheet({
    required this.product,
    required this.mealType,
    required this.onLog,
    required this.onRescan,
  });

  @override
  State<_ProductConfirmSheet> createState() => _ProductConfirmSheetState();
}

class _ProductConfirmSheetState extends State<_ProductConfirmSheet> {
  int _servings = 1;
  bool _logging = false;

  String get _mealLabel {
    switch (widget.mealType) {
      case 'breakfast': return 'Breakfast';
      case 'lunch':     return 'Lunch';
      case 'dinner':    return 'Dinner';
      default:          return 'Snack';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final cal = p.caloriesForServings(_servings);
    final protein = p.proteinForServings(_servings);
    final carbs = p.carbsForServings(_servings);
    final fat = p.fatForServings(_servings);

    return Container(
      decoration: const BoxDecoration(
        color: v3White,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Handle
            Center(
              child: Container(width: 40, height: 4,
                decoration: BoxDecoration(color: const Color(0xFFE0E0E0), borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 16),

            // Product header
            Row(
              children: [
                // Product image
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: p.imageUrl.isNotEmpty
                      ? Image.network(p.imageUrl, width: 64, height: 64, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _imgPlaceholder())
                      : _imgPlaceholder(),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: v3Ink),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (p.brand.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(p.brand, style: const TextStyle(fontSize: 12, color: v3Muted)),
                      ],
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
            const Divider(height: 1, color: Color(0xFFF0F2F5)),
            const SizedBox(height: 20),

            // Calorie big number
            Center(
              child: Column(
                children: [
                  Text(
                    '$cal',
                    style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: v3Green, height: 1),
                  ),
                  const Text('kcal', style: TextStyle(fontSize: 14, color: v3Muted, fontWeight: FontWeight.w600)),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Macro row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _MacroChip(label: 'Protein', value: '${protein.toStringAsFixed(1)}g', color: const Color(0xFF2196F3)),
                _MacroChip(label: 'Carbs',   value: '${carbs.toStringAsFixed(1)}g',   color: const Color(0xFFFF9800)),
                _MacroChip(label: 'Fat',     value: '${fat.toStringAsFixed(1)}g',     color: const Color(0xFFE53935)),
              ],
            ),

            const SizedBox(height: 20),

            // Serving selector
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F8F3),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFDDE3D5)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.restaurant_rounded, size: 18, color: v3Muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Serving: ${p.servingLabel.isNotEmpty ? p.servingLabel : '${p.servingSize.round()}g'}',
                      style: const TextStyle(fontSize: 13, color: v3Muted, fontWeight: FontWeight.w500),
                    ),
                  ),
                  // Stepper
                  Row(
                    children: [
                      _StepBtn(
                        icon: Icons.remove,
                        onTap: () { if (_servings > 1) setState(() => _servings--); },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text(
                          '$_servings',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: v3Ink),
                        ),
                      ),
                      _StepBtn(
                        icon: Icons.add,
                        onTap: () { if (_servings < 20) setState(() => _servings++); },
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Add button
            SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _logging ? null : () async {
                  setState(() => _logging = true);
                  try {
                    await widget.onLog(_servings);
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to log: $e'), backgroundColor: const Color(0xFFE53935)),
                      );
                      setState(() => _logging = false);
                    }
                  }
                },
                icon: _logging
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_circle_outline_rounded, size: 20),
                label: Text(
                  _logging ? 'Adding…' : 'Add to $_mealLabel',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: v3Green,
                  foregroundColor: v3White,
                  disabledBackgroundColor: const Color(0xFFDDE3D5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Rescan button
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: widget.onRescan,
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                label: const Text('Scan Different Product', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: v3Muted,
                  side: const BorderSide(color: Color(0xFFDDE3D5)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imgPlaceholder() => Container(
    width: 64, height: 64,
    decoration: BoxDecoration(color: const Color(0xFFF0F5F0), borderRadius: BorderRadius.circular(12)),
    child: const Icon(Icons.inventory_2_outlined, color: v3Green, size: 28),
  );
}

class _MacroChip extends StatelessWidget {
  const _MacroChip({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
      const SizedBox(height: 2),
      Text(label, style: const TextStyle(fontSize: 11, color: v3Muted, fontWeight: FontWeight.w600)),
    ],
  );
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 30, height: 30,
      decoration: BoxDecoration(
        color: const Color(0xFFE6F4EE),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 16, color: v3Green),
    ),
  );
}
