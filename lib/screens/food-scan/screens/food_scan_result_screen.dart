import 'package:calorai/api/api_call.dart';
import 'package:calorai/models/FoodData.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/food_scan_model.dart';
import '../services/food_scan_service.dart';

const _v3Green = Color(0xFF00834A);
const _v3Ink = Color(0xFF101116);
const _v3Muted = Color(0xFF62708E);
const _v3Fill = Color(0xFFECEFE8);
const _v3Border = Color(0xFFDDE3D5);

class FoodScanResultScreen extends StatefulWidget {
  final String userId;
  final FoodScanModel scan;

  const FoodScanResultScreen({
    super.key,
    required this.userId,
    required this.scan,
  });

  @override
  State<FoodScanResultScreen> createState() => _FoodScanResultScreenState();
}

class _FoodScanResultScreenState extends State<FoodScanResultScreen> {
  late FoodScanModel scan;
  final _service = FoodScanService();

  bool _adding = false;
  bool _deleting = false;

  // Local quantity multipliers per detected item (index → qty)
  late List<int> _quantities;

  @override
  void initState() {
    super.initState();
    scan = widget.scan;
    _quantities = List.filled(scan.detectedItems.length, 1);
  }

  // ── Totals recalculated from local quantities ──────────────────────────────
  double get _adjCalories => _sum((i, q) => i.calories * q);
  double get _adjProtein  => _sum((i, q) => i.protein * q);
  double get _adjCarbs    => _sum((i, q) => i.carbs * q);
  double get _adjFats     => _sum((i, q) => i.fats * q);

  double _sum(double Function(DetectedFoodItem, int) fn) {
    double total = 0;
    for (var i = 0; i < scan.detectedItems.length; i++) {
      total += fn(scan.detectedItems[i], _quantities[i]);
    }
    return total;
  }

  void _changeQty(int index, int delta) {
    final newVal = (_quantities[index] + delta).clamp(1, 20);
    setState(() => _quantities[index] = newVal);
  }

  /// Detect meal type from the current time of day.
  String _mealTypeForNow() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 11) return 'breakfast';
    if (hour >= 11 && hour < 15) return 'lunch';
    if (hour >= 15 && hour < 20) return 'dinner';
    return 'snack';
  }

  Future<void> _addToLog() async {
    try {
      setState(() => _adding = true);

      // ── Step 1: Mark the scan record as added ──────────────────────
      await _service.addToLog(scanId: scan.id, userId: widget.userId);

      // ── Step 2: Write to the food log ──────────────────────────────
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final names =
          scan.detectedItems.map((i) => i.name).take(2).join(' + ');
      final mealName = names.isNotEmpty ? names : 'AI Scanned Meal';

      final food = Food(
        name: mealName,
        brand: 'CalorAI Scan',
        description: scan.detectedItems.length > 1
            ? '${scan.detectedItems.length} items detected'
            : null,
        servingSize: 1,
        servingUnit: 'serving',
        servingsPerContainer: 1,
        source: 'user',
        nutrients: Nutrients(
          calories: _adjCalories,
          proteinG: _adjProtein,
          carbsG: _adjCarbs,
          fatsG: _adjFats,
          saturatedFatG: 0,
          polyunsaturatedFatG: 0,
          monounsaturatedFatG: 0,
          transFatG: 0,
          cholesterolMg: 0,
          fiberG: 0,
          sugarG: 0,
          sodiumMg: 0,
          potassiumMg: 0,
          vitaminAMcg: 0,
          vitaminCMg: 0,
          calciumMg: 0,
          ironMg: 0,
        ),
      );

      final foodData = await ApiCall().addFood(food, token);
      final createdId = foodData.food?.id ?? '';

      if (createdId.isNotEmpty) {
        final now = DateTime.now();
        final date = DateFormat('yyyy-MM-dd').format(now);
        final time = DateFormat('hh:mm a').format(now);
        await ApiCall().addFoodLog(
            date, time, _mealTypeForNow(), createdId, 1, 'ai-scan', token);
      }

      // ── Step 3: Refresh scan to sync flags ─────────────────────────
      try {
        final refreshed = await _service.getSingleScan(
            scanId: scan.id, userId: widget.userId);
        if (mounted) setState(() => scan = refreshed);
      } catch (_) {}

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Added to today's food log ✓"),
        behavior: SnackBarBehavior.floating,
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _deleteScan() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Scan?'),
        content:
            const Text('This scan will be permanently removed. Are you sure?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      setState(() => _deleting = true);
      await _service.deleteScan(scanId: scan.id, userId: widget.userId);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Scan deleted')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _deleting = false);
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
          'Scan Result',
          style: TextStyle(
              color: _v3Ink, fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: _deleting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: _v3Ink))
                : const Icon(Icons.more_vert, color: _v3Ink),
            onPressed: _deleting ? null : _deleteScan,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ── Food image ───────────────────────────────────────
                if (scan.imageUrl.isNotEmpty)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.network(
                          scan.imageUrl,
                          height: 230,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      // Label chips overlaid on image
                      Positioned(
                        bottom: 12,
                        left: 12,
                        right: 12,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: scan.detectedItems
                              .take(4)
                              .map((item) => Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.92),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      item.name,
                                      style: const TextStyle(
                                        color: _v3Green,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ))
                              .toList(),
                        ),
                      ),
                    ],
                  ),

                const SizedBox(height: 16),

                // ── Calorie summary card ─────────────────────────────
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _v3Border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Calories row
                      Row(
                        children: [
                          const Text('🔥', style: TextStyle(fontSize: 28)),
                          const SizedBox(width: 10),
                          Text(
                            '${_adjCalories.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.w900,
                              color: _v3Ink,
                              height: 1,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'kcal',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: _v3Muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // Macro row
                      Row(
                        children: [
                          _MacroTile(
                            icon: '🥦',
                            label: 'Protein',
                            value: '${_adjProtein.toStringAsFixed(0)}g',
                            color: _v3Green,
                          ),
                          _MacroTile(
                            icon: '💧',
                            label: 'Carbs',
                            value: '${_adjCarbs.toStringAsFixed(0)}g',
                            color: const Color(0xFF2196F3),
                          ),
                          _MacroTile(
                            icon: '🔥',
                            label: 'Fats',
                            value: '${_adjFats.toStringAsFixed(0)}g',
                            color: const Color(0xFFFF6B00),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ── Status chips ─────────────────────────────────────
                if (scan.isConfirmed || scan.addedToFoodLog) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (scan.isConfirmed)
                        _StatusChip(
                            text: 'Confirmed ✓', color: _v3Green),
                      if (scan.addedToFoodLog)
                        _StatusChip(
                            text: 'Logged ✓',
                            color: const Color(0xFF2196F3)),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],

                // ── Detected Ingredients ─────────────────────────────
                const Text(
                  'Detected Ingredients',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: _v3Ink,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Adjust portions if needed.',
                  style: TextStyle(color: _v3Muted, fontSize: 13),
                ),
                const SizedBox(height: 14),

                ...List.generate(scan.detectedItems.length, (i) {
                  final item = scan.detectedItems[i];
                  final qty = _quantities[i];
                  final itemCal =
                      (item.calories * qty).toStringAsFixed(0);
                  return _IngredientRow(
                    item: item,
                    qty: qty,
                    adjustedCalories: itemCal,
                    onMinus: () => _changeQty(i, -1),
                    onPlus: () => _changeQty(i, 1),
                  );
                }),

                const SizedBox(height: 16),

                // ── Notes ────────────────────────────────────────────
                if (scan.notes.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _v3Fill,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(scan.notes,
                        style: const TextStyle(
                            fontSize: 13, color: _v3Muted, height: 1.5)),
                  ),
                  const SizedBox(height: 16),
                ],

                // ── Disclaimer ───────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F5F5),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE8E8E8)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline,
                          size: 14, color: Colors.grey),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Estimates are based on USDA FoodData Central and FDA Dietary Guidelines. Actual values may vary. Not medical advice.',
                          style: TextStyle(
                              fontSize: 11,
                              color: Colors.black45,
                              height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),

          // ── Add to Food Log button (sticky bottom) ────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(
                16, 8, 16, MediaQuery.of(context).padding.bottom + 12),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed:
                    _adding || scan.addedToFoodLog ? null : _addToLog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: scan.addedToFoodLog
                      ? _v3Green.withOpacity(0.6)
                      : _v3Green,
                  disabledBackgroundColor: scan.addedToFoodLog
                      ? _v3Green.withOpacity(0.6)
                      : Colors.grey.shade300,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: _adding
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: Colors.white),
                      )
                    : Text(
                        scan.addedToFoodLog
                            ? 'Added to Food Log ✓'
                            : 'Add to Food Log',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Macro tile ────────────────────────────────────────────────────────────────
class _MacroTile extends StatelessWidget {
  final String icon, label, value;
  final Color color;

  const _MacroTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(icon, style: const TextStyle(fontSize: 20)),
          const SizedBox(height: 4),
          Text(label,
              style:
                  const TextStyle(fontSize: 12, color: _v3Muted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: _v3Ink,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Status chip ───────────────────────────────────────────────────────────────
class _StatusChip extends StatelessWidget {
  final String text;
  final Color color;

  const _StatusChip({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

// ── Ingredient row with qty stepper ──────────────────────────────────────────
class _IngredientRow extends StatelessWidget {
  final DetectedFoodItem item;
  final int qty;
  final String adjustedCalories;
  final VoidCallback onMinus, onPlus;

  const _IngredientRow({
    required this.item,
    required this.qty,
    required this.adjustedCalories,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _v3Border),
      ),
      child: Row(
        children: [
          // Food icon placeholder
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: _v3Fill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.fastfood_rounded,
                color: _v3Muted, size: 24),
          ),
          const SizedBox(width: 12),
          // Name + portion + calories
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: _v3Ink,
                  ),
                ),
                if (item.estimatedQuantity.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.estimatedQuantity,
                    style: const TextStyle(
                        fontSize: 12, color: _v3Muted),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  '$adjustedCalories kcal',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFFF6B00),
                  ),
                ),
              ],
            ),
          ),
          // Qty stepper
          Row(
            children: [
              _StepBtn(icon: Icons.remove, onTap: onMinus),
              SizedBox(
                width: 32,
                child: Center(
                  child: Text(
                    '$qty',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _v3Ink,
                    ),
                  ),
                ),
              ),
              _StepBtn(icon: Icons.add, onTap: onPlus),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _StepBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: _v3Fill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _v3Border),
        ),
        child: Icon(icon, size: 18, color: _v3Ink),
      ),
    );
  }
}
