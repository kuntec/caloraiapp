import 'package:calorai/services/free_generations.dart';
import 'package:calorai/screens/v3/widgets/free_tries_badge.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/services/analytics_service.dart';
import 'package:calorai/services/challenge_tracker.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Data models
// ─────────────────────────────────────────────────────────────────────────────

class _AiItem {
  String name;
  String quantity;
  int calories;
  double proteinG;
  double carbsG;
  double fatsG;

  _AiItem({
    required this.name,
    required this.quantity,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
  });

  factory _AiItem.fromJson(Map<String, dynamic> j) => _AiItem(
        name: (j['name'] as String? ?? '').trim(),
        quantity: (j['quantity'] as String? ?? '').trim(),
        calories: (j['calories'] as num?)?.round() ?? 0,
        proteinG: (j['protein_g'] as num?)?.toDouble() ?? 0,
        carbsG: (j['carbs_g'] as num?)?.toDouble() ?? 0,
        fatsG: (j['fats_g'] as num?)?.toDouble() ?? 0,
      );
}

enum _MsgType {
  userText,
  userImage,
  aiThinking,
  aiMealCard,
  aiNotFood,
  aiError,
  aiText
}

class _ChatMsg {
  final _MsgType type;
  final String? text;
  final Uint8List? imageBytes;
  List<_AiItem>? items;
  int? totalCalories;
  double? totalProtein;
  double? totalCarbs;
  double? totalFat;
  String? confidence;
  bool logged;

  _ChatMsg({
    required this.type,
    this.text,
    this.imageBytes,
    this.items,
    this.totalCalories,
    this.totalProtein,
    this.totalCarbs,
    this.totalFat,
    this.confidence,
    this.logged = false,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────

class V3AiMealLoggerScreen extends StatefulWidget {
  final String mealType;
  final String date;
  final VoidCallback? onLogged;

  const V3AiMealLoggerScreen({
    super.key,
    required this.mealType,
    required this.date,
    this.onLogged,
  });

  @override
  State<V3AiMealLoggerScreen> createState() => _V3AiMealLoggerScreenState();
}

class _V3AiMealLoggerScreenState extends State<V3AiMealLoggerScreen> {
  final _textCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  final _picker = ImagePicker();

  final List<_ChatMsg> _messages = [];
  // Multi-turn context sent to backend with each request
  final List<Map<String, dynamic>> _history = [];

  bool _isSending = false;
//  bool _isListening = false;
  bool _speechAvailable = false;
  Uint8List? _pendingImage;

  @override
  void initState() {
    super.initState();
    _textCtrl.addListener(() => setState(() {}));
    // Greeting message
    _messages.add(_ChatMsg(
      type: _MsgType.aiText,
      text:
          'Hi! Describe what you ate — e.g. "2 chapati with dal and a cup of rice" — and I\'ll estimate the calories. You can also send a photo of your meal or use your voice. 🎙️',
    ));
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _scrollCtrl.dispose();

    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ── Image ──────────────────────────────────────────────────────────────────

  Future<void> _pickImage() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
      maxWidth: 1024,
    );
    if (file != null) {
      final bytes = await file.readAsBytes();
      setState(() => _pendingImage = bytes);
    }
  }

  Future<void> _pickCamera() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 60,
      maxWidth: 1024,
    );
    if (file != null) {
      final bytes = await file.readAsBytes();
      setState(() => _pendingImage = bytes);
    }
  }

  // ── Send ───────────────────────────────────────────────────────────────────

  Future<void> _send() async {
    final text = _textCtrl.text.trim();
    final image = _pendingImage;
    if ((text.isEmpty && image == null) || _isSending) return;

    // Clear inputs & add user bubble(s)
    setState(() {
      _textCtrl.clear();
      _pendingImage = null;
      _isSending = true;
      if (image != null) {
        _messages.add(_ChatMsg(
            type: _MsgType.userImage,
            imageBytes: image,
            text: text.isNotEmpty ? text : null));
      } else {
        _messages.add(_ChatMsg(type: _MsgType.userText, text: text));
      }
      _messages.add(_ChatMsg(type: _MsgType.aiThinking));
    });
    _scrollToBottom();

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final body = <String, dynamic>{
        'text': text.isNotEmpty
            ? text
            : (image != null ? 'What food is in this image?' : ''),
        'mealType': widget.mealType,
        'date': widget.date,
        'history': _history,
        if (image != null) 'imageBase64': base64Encode(image),
      };

      final response = await http
          .post(
            Uri.parse(APIResource.AI_PARSE_MEAL),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 40));

      if (!mounted) return;
      // Remove thinking bubble
      setState(() => _messages.removeLast());

      if (FreeGenerations.isLimitResponse(response)) {
        // The free tries are used up: the paywall opens.
        setState(() => _isSending = false);
        await FreeGenerations.showPaywall(context);
        return;
      }

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final data = json['data'] as Map<String, dynamic>?;

        // Add user turn to history
        _history.add({
          'role': 'user',
          'content': text.isNotEmpty ? text : '[image uploaded]',
        });

        if (data?['not_food'] != true) FreeGenerations.markUsed(FreeGenerations.aiMealLogger);
        if (data?['not_food'] == true) {
          // AI refused — not food related
          _history.add({'role': 'assistant', 'content': jsonEncode(data)});
          setState(() {
            _messages.add(_ChatMsg(
              type: _MsgType.aiNotFood,
              text: data?['message'] ??
                  'I can only help with food logging. Please describe what you ate.',
            ));
            _isSending = false;
          });
        } else if (data?['items'] != null) {
          final rawItems = data!['items'] as List<dynamic>;
          final items = rawItems
              .map((i) => _AiItem.fromJson(i as Map<String, dynamic>))
              .toList();

          final totalCal = (data['totalCalories'] as num?)?.round() ??
              items.fold<int>(0, (s, i) => s + i.calories);
          final totalP = (data['totalProtein'] as num?)?.toDouble() ??
              items.fold<double>(0.0, (s, i) => s + i.proteinG);
          final totalC = (data['totalCarbs'] as num?)?.toDouble() ??
              items.fold<double>(0.0, (s, i) => s + i.carbsG);
          final totalF = (data['totalFat'] as num?)?.toDouble() ??
              items.fold<double>(0.0, (s, i) => s + i.fatsG);

          _history.add({'role': 'assistant', 'content': jsonEncode(data)});
          final confidence = (data['confidence'] as String?) ?? 'medium';
          AnalyticsService.aiMealParsed(
            confidence: confidence,
            itemCount: items.length,
            totalCalories: totalCal,
            usedImage: image != null,
          );
          setState(() {
            _messages.add(_ChatMsg(
              type: _MsgType.aiMealCard,
              items: items,
              totalCalories: totalCal,
              totalProtein: totalP,
              totalCarbs: totalC,
              totalFat: totalF,
              confidence: confidence,
              text: data['message'] as String?,
            ));
            _isSending = false;
          });
        } else {
          setState(() {
            _messages.add(_ChatMsg(
              type: _MsgType.aiError,
              text:
                  'Could not parse that. Try rephrasing — e.g. "I had 2 roti, 1 cup dal and rice".',
            ));
            _isSending = false;
          });
        }
      } else {
        setState(() {
          _messages.add(_ChatMsg(
            type: _MsgType.aiError,
            text: 'Server error (${response.statusCode}). Please try again.',
          ));
          _isSending = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      // Remove thinking bubble if still there
      if (_messages.isNotEmpty && _messages.last.type == _MsgType.aiThinking) {
        setState(() => _messages.removeLast());
      }
      setState(() {
        _messages.add(_ChatMsg(
          type: _MsgType.aiError,
          text: 'Network error. Please check your connection.',
        ));
        _isSending = false;
      });
    }
    _scrollToBottom();
  }

  // ── Log confirmed meal ─────────────────────────────────────────────────────

  Future<void> _logMeal(_ChatMsg card) async {
    if (card.logged || _isSending) return;
    final items = card.items!;
    setState(() => _isSending = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final time = DateFormat('hh:mm a').format(DateTime.now());

      for (final item in items) {
        await http
            .post(
              Uri.parse(APIResource.ADD_FOOD_LOG),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                'mealType': widget.mealType,
                'date': widget.date,
                'time': time,
                'source': 'ai',
                'foodNameSnapshot': item.quantity.isNotEmpty
                    ? '${item.name} (${item.quantity})'
                    : item.name,
                'nutrients': {
                  'calories': item.calories,
                  'protein_g': item.proteinG,
                  'carbs_g': item.carbsG,
                  'fats_g': item.fatsG,
                },
              }),
            )
            .timeout(const Duration(seconds: 10));
      }

      if (!mounted) return;
      final totalCal = items.fold<int>(0, (s, i) => s + i.calories);
      AnalyticsService.aiMealLogged(
        mealType: widget.mealType,
        calories: totalCal,
      );
      setState(() {
        card.logged = true;
        _isSending = false;
      });
      ChallengeTracker.onFoodLogged();
      widget.onLogged?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              '${items.length} item${items.length > 1 ? "s" : ""} logged! 🎉'),
          backgroundColor: v3Green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to log: $e'),
          backgroundColor: v3Red,
        ),
      );
    }
  }

  // ── Edit individual item ───────────────────────────────────────────────────

  Future<void> _editItem(_AiItem item, _ChatMsg card) async {
    final nameCtrl = TextEditingController(text: item.name);
    final qtyCtrl = TextEditingController(text: item.quantity);
    final calCtrl = TextEditingController(text: item.calories.toString());

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: v3White,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Edit Item',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogField(nameCtrl, 'Food name'),
            const SizedBox(height: 10),
            _dialogField(qtyCtrl, 'Quantity (e.g. 1 cup)'),
            const SizedBox(height: 10),
            _dialogField(calCtrl, 'Calories (kcal)',
                keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(_, false),
            child: Text('Cancel', style: TextStyle(color: v3Muted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: v3Green,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              elevation: 0,
            ),
            onPressed: () => Navigator.pop(_, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      setState(() {
        if (nameCtrl.text.trim().isNotEmpty) item.name = nameCtrl.text.trim();
        if (qtyCtrl.text.trim().isNotEmpty) item.quantity = qtyCtrl.text.trim();
        item.calories = int.tryParse(calCtrl.text.trim()) ?? item.calories;
        // Recalculate card totals from items
        card.totalCalories = card.items!.fold<int>(0, (s, i) => s + i.calories);
      });
    }
    nameCtrl.dispose();
    qtyCtrl.dispose();
    calCtrl.dispose();
  }

  Widget _dialogField(TextEditingController ctrl, String hint,
      {TextInputType? keyboardType}) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: v3Muted, fontSize: 14),
        filled: true,
        fillColor: const Color(0xFFF0F5F0),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: v3Green, width: 1.5),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: v3Bg,
      appBar: AppBar(
        backgroundColor: v3Bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: v3Ink,
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('AI Meal Logger',
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800, color: v3Ink)),
            Text(
              '${_mealTypeLabel(widget.mealType)} · ${widget.date}',
              style: TextStyle(
                  fontSize: 12, color: v3Muted, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        // How many free tries are left (the PRO lock when none).
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 14),
            child: Center(child: FreeTriesBadge(feature: FreeGenerations.aiMealLogger)),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // ── Chat messages ──────────────────────────────────────────────
            Expanded(
              child: ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                itemCount: _messages.length,
                itemBuilder: (_, i) => _buildMessage(_messages[i]),
              ),
            ),
            // ── Pending image preview ──────────────────────────────────────
            if (_pendingImage != null) _buildImagePreview(),
            // ── Voice listening indicator ──────────────────────────────────
            // if (_isListening)
            //   Container(
            //     color: v3Green.withValues(alpha: 0.08),
            //     padding:
            //         const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            //     child: Row(
            //       children: [
            //         Container(
            //           width: 8,
            //           height: 8,
            //           decoration: BoxDecoration(
            //             color: const Color(0xFFE53935),
            //             borderRadius: BorderRadius.circular(4),
            //           ),
            //         ),
            //         const SizedBox(width: 8),
            //         Text('Listening… tap mic to stop',
            //             style: TextStyle(
            //                 fontSize: 13,
            //                 color: v3Green,
            //                 fontWeight: FontWeight.w600)),
            //       ],
            //     ),
            //   ),
            // ── Input bar ─────────────────────────────────────────────────
            _buildInputBar(),
          ],
        ),
      ),
    );
  }

  // ── Message builder ────────────────────────────────────────────────────────

  Widget _buildMessage(_ChatMsg msg) {
    switch (msg.type) {
      case _MsgType.userText:
        return _userBubble(msg.text ?? '');
      case _MsgType.userImage:
        return _userImageBubble(msg);
      case _MsgType.aiThinking:
        return _thinkingBubble();
      case _MsgType.aiMealCard:
        return _mealCardBubble(msg);
      case _MsgType.aiNotFood:
        return _aiBubble(
          msg.text ?? '',
          icon: Icons.block_rounded,
          iconColor: const Color(0xFFE53935),
          bgColor: const Color(0xFFFFF3F3),
        );
      case _MsgType.aiError:
        return _aiBubble(
          msg.text ?? '',
          icon: Icons.warning_amber_rounded,
          iconColor: v3Orange,
          bgColor: const Color(0xFFFFF8F0),
        );
      case _MsgType.aiText:
        return _aiBubble(msg.text ?? '');
    }
  }

  // ── Bubbles ────────────────────────────────────────────────────────────────

  Widget _userBubble(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Align(
          alignment: Alignment.centerRight,
          child: Container(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.72),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: v3Green,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(4),
              ),
            ),
            child: Text(text,
                style: const TextStyle(
                    color: Colors.white, fontSize: 15, height: 1.4)),
          ),
        ),
      );

  Widget _userImageBubble(_ChatMsg msg) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Align(
          alignment: Alignment.centerRight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
                child: Image.memory(
                  msg.imageBytes!,
                  width: 200,
                  height: 150,
                  fit: BoxFit.cover,
                ),
              ),
              if (msg.text != null && msg.text!.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.72),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: v3Green,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(msg.text!,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 15)),
                ),
            ],
          ),
        ),
      );

  Widget _aiBubble(
    String text, {
    IconData icon = Icons.auto_awesome_rounded,
    Color? iconColor,
    Color? bgColor,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Container(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.80),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: bgColor ?? v3White,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2)),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  margin: const EdgeInsets.only(right: 10, top: 1),
                  decoration: BoxDecoration(
                    color: iconColor ?? v3Green,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: Colors.white, size: 15),
                ),
                Flexible(
                  child: Text(text,
                      style:
                          TextStyle(color: v3Ink, fontSize: 15, height: 1.45)),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _thinkingBubble() => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: v3White,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2)),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color: v3Green,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.auto_awesome_rounded,
                      color: Colors.white, size: 15),
                ),
                SizedBox(
                  width: 32,
                  height: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(3, (i) => _Dot(delay: i * 200)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  // ── Meal card ──────────────────────────────────────────────────────────────

  Widget _mealCardBubble(_ChatMsg msg) {
    final items = msg.items!;
    final lowConf = msg.confidence == 'low';
    final medConf = msg.confidence == 'medium';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.90),
          decoration: BoxDecoration(
            color: v3White,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(18),
            ),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                decoration: BoxDecoration(
                  color: v3Green.withValues(alpha: 0.08),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(18),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: v3Green,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.restaurant_rounded,
                          color: Colors.white, size: 15),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Found ${items.length} item${items.length > 1 ? "s" : ""}',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: v3Ink),
                    ),
                    const Spacer(),
                    if (msg.logged)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: v3Green.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_rounded,
                                size: 13, color: v3Green),
                            const SizedBox(width: 4),
                            Text('Logged',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: v3Green)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              // Items list
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: Column(
                  children: items.asMap().entries.map((e) {
                    final item = e.value;
                    return GestureDetector(
                      onTap: msg.logged ? null : () => _editItem(item, msg),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.name,
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: v3Ink)),
                                  if (item.quantity.isNotEmpty)
                                    Text(item.quantity,
                                        style: TextStyle(
                                            fontSize: 12, color: v3Muted)),
                                ],
                              ),
                            ),
                            Text('${item.calories} kcal',
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: v3Orange)),
                            if (!msg.logged) ...[
                              const SizedBox(width: 6),
                              Icon(Icons.edit_rounded,
                                  size: 13, color: v3Muted),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              // Divider + totals
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Divider(color: const Color(0xFFEEF2E8), thickness: 1),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Total: ${msg.totalCalories} kcal',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: v3Ink),
                      ),
                    ),
                    _MacroPill('P ${msg.totalProtein?.toStringAsFixed(0)}g',
                        const Color(0xFF4CAF50)),
                    const SizedBox(width: 4),
                    _MacroPill(
                        'C ${msg.totalCarbs?.toStringAsFixed(0)}g', v3Orange),
                    const SizedBox(width: 4),
                    _MacroPill('F ${msg.totalFat?.toStringAsFixed(0)}g',
                        const Color(0xFFE91E63)),
                  ],
                ),
              ),

              // Confidence warning
              if ((lowConf || medConf) && !msg.logged)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: lowConf
                          ? const Color(0xFFFFF3E0)
                          : const Color(0xFFF5F5F5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            size: 14, color: lowConf ? v3Orange : v3Muted),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            lowConf
                                ? '⚠️ Low confidence — quantities may be rough estimates. Tap any item to edit.'
                                : 'Estimates based on typical serving sizes. Tap to edit.',
                            style: TextStyle(
                                fontSize: 11,
                                color: lowConf ? v3Orange : v3Muted,
                                height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Log button
              if (!msg.logged)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: v3Green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                      onPressed: _isSending ? null : () => _logMeal(msg),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(
                        'Log this meal',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Image preview strip ────────────────────────────────────────────────────

  Widget _buildImagePreview() => Container(
        color: v3White,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Row(
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(_pendingImage!,
                      width: 56, height: 56, fit: BoxFit.cover),
                ),
                Positioned(
                  top: -2,
                  right: -2,
                  child: GestureDetector(
                    onTap: () => setState(() => _pendingImage = null),
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                          color: Colors.black54, shape: BoxShape.circle),
                      child: const Icon(Icons.close_rounded,
                          size: 12, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'Photo attached — add a note or send directly.',
                style: TextStyle(fontSize: 13, color: v3Muted),
              ),
            ),
          ],
        ),
      );

  // ── Input bar ──────────────────────────────────────────────────────────────

  Widget _buildInputBar() => Container(
        decoration: BoxDecoration(
          color: v3White,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          children: [
            // Camera / image button
            GestureDetector(
              onTap: _isSending ? null : _showImageSourceSheet,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F5F0),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.add_photo_alternate_rounded,
                    size: 20, color: _isSending ? v3Muted : v3Green),
              ),
            ),
            const SizedBox(width: 8),

            // Text field
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F5F0),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _textCtrl,
                        maxLines: 4,
                        minLines: 1,
                        textCapitalization: TextCapitalization.sentences,
                        style: TextStyle(fontSize: 15, color: v3Ink),
                        decoration: InputDecoration(
                          hintText: 'What did you eat?',
                          hintStyle: TextStyle(color: v3Muted, fontSize: 15),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    // Mic button (inside field)
                    // GestureDetector(
                    //   onTap: _isSending ? null : _toggleListening,
                    //   child: Padding(
                    //     padding: const EdgeInsets.only(right: 8),
                    //     child: Icon(
                    //       _isListening
                    //           ? Icons.mic_rounded
                    //           : Icons.mic_none_rounded,
                    //       size: 22,
                    //       color: _isListening
                    //           ? const Color(0xFFE53935)
                    //           : (_speechAvailable ? v3Green : v3Muted),
                    //     ),
                    //   ),
                    // ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Send button
            GestureDetector(
              onTap: (_isSending ||
                      (_textCtrl.text.trim().isEmpty && _pendingImage == null))
                  ? null
                  : _send,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: (_isSending ||
                          (_textCtrl.text.trim().isEmpty &&
                              _pendingImage == null))
                      ? const Color(0xFFCCE0D5)
                      : v3Green,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _isSending
                    ? Padding(
                        padding: const EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded,
                        size: 18, color: Colors.white),
              ),
            ),
          ],
        ),
      );

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: v3White,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: v3Green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.camera_alt_rounded, color: v3Green),
                ),
                title: const Text('Take a photo',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Use your camera'),
                onTap: () {
                  Navigator.pop(context);
                  _pickCamera();
                },
              ),
              ListTile(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: v3Green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.photo_library_rounded, color: v3Green),
                ),
                title: const Text('Choose from gallery',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Pick an existing photo'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _mealTypeLabel(String type) {
    switch (type.toLowerCase()) {
      case 'breakfast':
        return '🌅 Breakfast';
      case 'lunch':
        return '☀️ Lunch';
      case 'dinner':
        return '🌙 Dinner';
      case 'snack':
      case 'snacks':
        return '🍎 Snack';
      default:
        return type;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Small helper widgets
// ─────────────────────────────────────────────────────────────────────────────

class _MacroPill extends StatelessWidget {
  final String label;
  final Color color;
  const _MacroPill(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w700, color: color)),
      );
}

class _Dot extends StatefulWidget {
  final int delay;
  const _Dot({required this.delay});

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600))
      ..repeat(reverse: true);
    _anim = Tween(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _anim,
        child: Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: const Color(0xFF00834A),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );
}
