import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calorai/services/challenge_tracker.dart';

class V3VoiceLogScreen extends StatefulWidget {
  final String mealType;
  final String date;
  final VoidCallback onLogged;

  const V3VoiceLogScreen({
    super.key,
    required this.mealType,
    required this.date,
    required this.onLogged,
  });

  @override
  State<V3VoiceLogScreen> createState() => _V3VoiceLogScreenState();
}

class _V3VoiceLogScreenState extends State<V3VoiceLogScreen>
    with TickerProviderStateMixin {
  final _recorder = AudioRecorder();

  bool _isRecording = false;
  bool _isProcessing = false;
  String? _transcript;
  List<_ParsedItem> _items = [];
  String? _errorMsg;
  String? _audioPath;

  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;
  late AnimationController _dotCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.18).animate(
        CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
    _dotCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat();
    _pulseCtrl.stop();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _dotCtrl.dispose();
    _recorder.dispose();
    super.dispose();
  }

  // ── Recording ────────────────────────────────────────────────────────────────

  Future<void> _startRecording() async {
    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      setState(() => _errorMsg = 'Microphone permission is required.');
      return;
    }

    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/voice_log_${DateTime.now().millisecondsSinceEpoch}.m4a';

    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);

    setState(() {
      _isRecording = true;
      _audioPath = path;
      _transcript = null;
      _items = [];
      _errorMsg = null;
    });
    _pulseCtrl.repeat(reverse: true);
  }

  Future<void> _stopRecording() async {
    final path = await _recorder.stop();
    _pulseCtrl.stop();
    _pulseCtrl.reset();

    if (path == null) {
      setState(() {
        _isRecording = false;
        _errorMsg = 'Recording failed. Please try again.';
      });
      return;
    }

    setState(() {
      _isRecording = false;
      _isProcessing = true;
    });

    await _analyzeAudio(path);
  }

  // ── API call ─────────────────────────────────────────────────────────────────

  Future<void> _analyzeAudio(String audioPath) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final file = File(audioPath);
      final bytes = await file.readAsBytes();

      final request = http.MultipartRequest('POST', Uri.parse(APIResource.VOICE_FOOD_LOG))
        ..headers['Authorization'] = 'Bearer $token'
        ..files.add(http.MultipartFile.fromBytes(
          'audio',
          bytes,
          filename: 'recording.m4a',
          contentType: MediaType('audio', 'm4a'),
        ));

      final streamed = await request.send().timeout(const Duration(seconds: 60));
      final res = await http.Response.fromStream(streamed);

      if (!mounted) return;

      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final transcript = body['transcript'] as String? ?? '';
        final rawItems = (body['items'] as List?) ?? [];
        final items = rawItems.map((e) => _ParsedItem.fromJson(e as Map<String, dynamic>)).toList();

        setState(() {
          _transcript = transcript;
          _items = items;
          _isProcessing = false;
        });
      } else {
        final body = jsonDecode(res.body) as Map<String, dynamic>?;
        setState(() {
          _errorMsg = body?['error'] as String? ?? 'Analysis failed';
          _isProcessing = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = 'Could not connect to server. Please try again.';
        _isProcessing = false;
      });
    }
  }

  // ── Log confirmed items ───────────────────────────────────────────────────────

  Future<void> _logItems() async {
    setState(() => _isProcessing = true);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    int logged = 0;

    for (final item in _items) {
      if (!item.selected) continue;
      try {
        // Step 1: add food
        final foodRes = await http.post(
          Uri.parse(APIResource.ADD_FOOD),
          headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
          body: jsonEncode({
            'name': item.name,
            'calories': item.calories,
            'protein': item.protein,
            'carbs': item.carbs,
            'fat': item.fat,
            'source': 'voice',
          }),
        );
        if (foodRes.statusCode != 201 && foodRes.statusCode != 200) continue;
        final foodBody = jsonDecode(foodRes.body) as Map<String, dynamic>;
        final foodId = foodBody['food']?['_id'] as String? ?? foodBody['_id'] as String? ?? '';
        if (foodId.isEmpty) continue;

        // Step 2: log food
        await http.post(
          Uri.parse(APIResource.ADD_FOOD_LOG),
          headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
          body: jsonEncode({
            'foodId': foodId,
            'mealType': widget.mealType,
            'servings': item.quantity,
            'date': widget.date,
          }),
        );
        logged++;
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() => _isProcessing = false);

    if (logged > 0) {
      ChallengeTracker.onFoodLogged();
      widget.onLogged();
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$logged item${logged > 1 ? 's' : ''} logged successfully!'),
          backgroundColor: v3Green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } else {
      setState(() => _errorMsg = 'Nothing was logged. Please try again.');
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: v3Bg,
      appBar: AppBar(
        backgroundColor: v3Bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: v3Ink),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Voice Food Log',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: v3Ink)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const SizedBox(height: 8),
              Expanded(
                child: _items.isNotEmpty
                    ? _ResultView(
                        transcript: _transcript ?? '',
                        items: _items,
                        onItemToggled: (i, v) => setState(() => _items[i] = _items[i].copyWith(selected: v)),
                      )
                    : _RecordingHint(
                        isRecording: _isRecording,
                        isProcessing: _isProcessing,
                        transcript: _transcript,
                        errorMsg: _errorMsg,
                        dotCtrl: _dotCtrl,
                      ),
              ),
              const SizedBox(height: 16),
              if (_errorMsg != null && _items.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_errorMsg!, style: const TextStyle(color: v3Red, fontSize: 13), textAlign: TextAlign.center),
                ),
              if (_items.isNotEmpty)
                _LogButton(
                  isProcessing: _isProcessing,
                  onTap: _logItems,
                  selectedCount: _items.where((e) => e.selected).length,
                )
              else
                _MicButton(
                  isRecording: _isRecording,
                  isProcessing: _isProcessing,
                  pulseAnim: _pulseAnim,
                  onPointerDown: (_) { if (!_isProcessing && !_isRecording) _startRecording(); },
                  onPointerUp: (_) { if (_isRecording) _stopRecording(); },
                ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Mic button (hold to record) ─────────────────────────────────────────────

class _MicButton extends StatelessWidget {
  final bool isRecording;
  final bool isProcessing;
  final Animation<double> pulseAnim;
  final PointerDownEventListener onPointerDown;
  final PointerUpEventListener onPointerUp;

  const _MicButton({
    required this.isRecording,
    required this.isProcessing,
    required this.pulseAnim,
    required this.onPointerDown,
    required this.onPointerUp,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Listener(
          onPointerDown: onPointerDown,
          onPointerUp: onPointerUp,
          child: AnimatedBuilder(
            animation: pulseAnim,
            builder: (_, child) => Transform.scale(
              scale: isRecording ? pulseAnim.value : 1.0,
              child: child,
            ),
            child: Container(
              width: 88, height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isRecording ? v3Red : v3Green,
                boxShadow: [
                  BoxShadow(
                    color: (isRecording ? v3Red : v3Green).withValues(alpha: 0.35),
                    blurRadius: isRecording ? 28 : 18,
                    spreadRadius: isRecording ? 6 : 0,
                  ),
                ],
              ),
              child: Icon(
                isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                color: Colors.white,
                size: 38,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        AnimatedOpacity(
          opacity: isProcessing ? 0 : 1,
          duration: const Duration(milliseconds: 200),
          child: Text(
            isRecording ? 'Release to process' : 'Hold to record',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: v3Ink.withValues(alpha: 0.5),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Recording hint / processing view ────────────────────────────────────────

class _RecordingHint extends StatelessWidget {
  final bool isRecording;
  final bool isProcessing;
  final String? transcript;
  final String? errorMsg;
  final AnimationController dotCtrl;

  const _RecordingHint({
    required this.isRecording,
    required this.isProcessing,
    required this.transcript,
    required this.errorMsg,
    required this.dotCtrl,
  });

  @override
  Widget build(BuildContext context) {
    if (isProcessing) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: v3Green, strokeWidth: 3),
            const SizedBox(height: 20),
            AnimatedBuilder(
              animation: dotCtrl,
              builder: (_, __) {
                final dots = '.' * ((dotCtrl.value * 3).floor() + 1);
                return Text(
                  'Analyzing your food$dots',
                  style: TextStyle(fontSize: 16, color: v3Ink.withValues(alpha: 0.6)),
                );
              },
            ),
          ],
        ),
      );
    }

    if (isRecording) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.graphic_eq_rounded, size: 64, color: v3Red.withValues(alpha: 0.8)),
            const SizedBox(height: 20),
            Text('Listening…',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: v3Ink)),
            const SizedBox(height: 8),
            Text('Say what you ate, e.g.\n"Two boiled eggs, toast, and coffee"',
                style: TextStyle(fontSize: 14, color: v3Ink.withValues(alpha: 0.5)),
                textAlign: TextAlign.center),
          ],
        ),
      );
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 90, height: 90,
            decoration: BoxDecoration(
              color: v3Green.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.mic_none_rounded, size: 44, color: v3Green),
          ),
          const SizedBox(height: 24),
          const Text('Tell me what you ate',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: v3Ink)),
          const SizedBox(height: 10),
          Text(
            'Hold the mic button and describe your meal.\nAI will identify calories and macros.',
            style: TextStyle(fontSize: 14, color: v3Ink.withValues(alpha: 0.5), height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          _ExampleChip(text: '"Two boiled eggs and toast"'),
          const SizedBox(height: 10),
          _ExampleChip(text: '"A bowl of oatmeal with banana"'),
          const SizedBox(height: 10),
          _ExampleChip(text: '"Grilled chicken salad, large"'),
        ],
      ),
    );
  }
}

class _ExampleChip extends StatelessWidget {
  final String text;
  const _ExampleChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: v3Green.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: v3Green.withValues(alpha: 0.2)),
      ),
      child: Text(text, style: TextStyle(fontSize: 13, color: v3Ink.withValues(alpha: 0.65), fontStyle: FontStyle.italic)),
    );
  }
}

// ─── Result view ─────────────────────────────────────────────────────────────

class _ResultView extends StatelessWidget {
  final String transcript;
  final List<_ParsedItem> items;
  final void Function(int, bool) onItemToggled;

  const _ResultView({
    required this.transcript,
    required this.items,
    required this.onItemToggled,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        // Transcript card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: v3Green.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: v3Green.withValues(alpha: 0.15)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.record_voice_over_rounded, color: v3Green, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text('"$transcript"',
                    style: TextStyle(fontSize: 13, color: v3Ink.withValues(alpha: 0.7), fontStyle: FontStyle.italic, height: 1.4)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Text('Detected Items', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: v3Ink)),
            const Spacer(),
            Text('${items.where((e) => e.selected).length}/${items.length} selected',
                style: const TextStyle(fontSize: 12, color: v3Muted)),
          ],
        ),
        const SizedBox(height: 10),
        ...items.asMap().entries.map((entry) => _ItemTile(
          item: entry.value,
          onToggled: (v) => onItemToggled(entry.key, v),
        )),
      ],
    );
  }
}

class _ItemTile extends StatelessWidget {
  final _ParsedItem item;
  final ValueChanged<bool> onToggled;

  const _ItemTile({required this.item, required this.onToggled});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onToggled(!item.selected),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: item.selected ? v3Green.withValues(alpha: 0.06) : v3White,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: item.selected ? v3Green.withValues(alpha: 0.3) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 24, height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: item.selected ? v3Green : Colors.transparent,
                border: Border.all(
                  color: item.selected ? v3Green : v3Muted.withValues(alpha: 0.4),
                  width: 2,
                ),
              ),
              child: item.selected
                  ? const Icon(Icons.check, color: Colors.white, size: 14)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: v3Ink)),
                  const SizedBox(height: 2),
                  Text('${item.quantity} ${item.unit}',
                      style: const TextStyle(fontSize: 12, color: v3Muted)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _MacroPill('P ${item.protein.round()}g', const Color(0xFF3B82F6)),
                      const SizedBox(width: 6),
                      _MacroPill('C ${item.carbs.round()}g', const Color(0xFFF59E0B)),
                      const SizedBox(width: 6),
                      _MacroPill('F ${item.fat.round()}g', const Color(0xFFEF4444)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${item.calories.round()}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: v3Ink)),
                const Text('kcal', style: TextStyle(fontSize: 11, color: v3Muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroPill extends StatelessWidget {
  final String text;
  final Color color;
  const _MacroPill(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
    );
  }
}

// ─── Log button ───────────────────────────────────────────────────────────────

class _LogButton extends StatelessWidget {
  final bool isProcessing;
  final VoidCallback onTap;
  final int selectedCount;

  const _LogButton({required this.isProcessing, required this.onTap, required this.selectedCount});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: (isProcessing || selectedCount == 0) ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 56,
        decoration: BoxDecoration(
          color: selectedCount > 0 ? v3Green : v3Green.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: isProcessing
              ? const SizedBox(
                  width: 22, height: 22,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
              : Text(
                  selectedCount > 0
                      ? 'Log $selectedCount item${selectedCount > 1 ? 's' : ''}'
                      : 'Select items to log',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
                ),
        ),
      ),
    );
  }
}

// ─── Data model ───────────────────────────────────────────────────────────────

class _ParsedItem {
  final String name;
  final double quantity;
  final String unit;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final bool selected;

  const _ParsedItem({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.selected = true,
  });

  factory _ParsedItem.fromJson(Map<String, dynamic> j) => _ParsedItem(
    name: j['name'] as String? ?? 'Unknown',
    quantity: (j['quantity'] as num?)?.toDouble() ?? 1.0,
    unit: j['unit'] as String? ?? 'serving',
    calories: (j['calories'] as num?)?.toDouble() ?? 0,
    protein: (j['protein'] as num?)?.toDouble() ?? 0,
    carbs: (j['carbs'] as num?)?.toDouble() ?? 0,
    fat: (j['fat'] as num?)?.toDouble() ?? 0,
  );

  _ParsedItem copyWith({bool? selected}) => _ParsedItem(
    name: name, quantity: quantity, unit: unit,
    calories: calories, protein: protein, carbs: carbs, fat: fat,
    selected: selected ?? this.selected,
  );
}
