import 'package:calorai/screens/v3/widgets/free_tries_badge.dart';
import 'package:calorai/services/free_generations.dart';
import 'dart:async';

import 'package:calorai/screens/v3/chat/kalo_chat_service.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class _Msg {
  const _Msg(this.text, {required this.fromKalo});

  final String text;
  final bool fromKalo;
}

/// Chat with Kalo. The answers come from a [KaloChatService]; until the
/// backend has a chat endpoint that is the offline [LocalKaloChatService].
class KaloChatScreen extends StatefulWidget {
  const KaloChatScreen({
    super.key,
    this.service,
    this.chatContext,
  });

  /// Defaults to [ApiKaloChatService] (the backend, with offline fallback).
  final KaloChatService? service;

  /// Skips loading from SharedPreferences (tests).
  final KaloChatContext? chatContext;

  @override
  State<KaloChatScreen> createState() => _KaloChatScreenState();
}

class _KaloChatScreenState extends State<KaloChatScreen> {
  late final KaloChatService _service = widget.service ?? ApiKaloChatService();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _messages = [];
  List<String> _suggestions = kKaloStarters;

  /// Index of the Kalo message being typed out, or null.
  int? _typingIndex;
  List<String> _pendingSuggestions = const [];
  KaloChatContext _ctx = const KaloChatContext();
  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final ctx = widget.chatContext ?? await KaloChatContext.load();
    if (!mounted) return;
    setState(() {
      _ctx = ctx;
      _messages.add(_Msg(
        "Hi${ctx.firstName.isEmpty ? '' : ' ${ctx.firstName}'}! I'm ${ctx.companionName}. Ask me about your meals, your targets or "
        'how to stay on track.',
        fromKalo: true,
      ));
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _waiting) return;
    // 3 free messages, then the paywall; the typed text stays if the user leaves it.
    if (!await FreeGenerations.checkAndGate(context, FreeGenerations.chat)) return;
    if (!mounted) return;
    _input.clear();
    HapticFeedback.lightImpact();
    setState(() {
      _messages.add(_Msg(text, fromKalo: false));
      _suggestions = const [];
      _waiting = true;
    });
    _toBottom();
    try {
      final reply = await _service.reply(text, _ctx);
      if (!mounted) return;
      if (reply.counted) FreeGenerations.markUsed(FreeGenerations.chat);
      setState(() {
        _messages.add(_Msg(reply.text, fromKalo: true));
        _typingIndex = _messages.length - 1;
        _pendingSuggestions = reply.suggestions;
        _waiting = false;
      });
    } on FreeLimitReached {
      // The server says the free messages are used up (the phone had not heard yet).
      if (!mounted) return;
      setState(() {
        _messages.removeLast(); // the question that was not answered
        _waiting = false;
      });
      _input.text = text;
      await FreeGenerations.showPaywall(context);
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.add(const _Msg(
            "Sorry, I couldn't answer just now. Please try again.",
            fromKalo: true));
        _suggestions = kKaloStarters;
        _waiting = false;
      });
    }
    _toBottom();
  }

  /// The typewriter finished the latest Kalo message: offer the quick replies.
  void _typed(int index) {
    if (!mounted || _typingIndex != index) return;
    setState(() {
      _typingIndex = null;
      _suggestions = _pendingSuggestions;
    });
    _toBottom();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F3),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F8F3),
        elevation: 0,
        iconTheme: const IconThemeData(color: v3Ink),
        titleSpacing: 0,
        title: Row(
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: KaloLottie(
                clip: _waiting
                    ? KaloClip.thinking
                    : (_typingIndex != null ? KaloClip.talking : KaloClip.idle),
                width: 44,
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_ctx.companionName,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w900, color: v3Ink)),
                Text(_waiting ? 'thinking…' : (_typingIndex != null ? 'typing…' : 'your nutrition buddy'),
                    style: const TextStyle(fontSize: 12, color: v3Muted)),
              ],
            ),
          ],
        ),
        // How many free messages are left (the PRO lock when none).
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 14),
            child: Center(child: FreeTriesBadge(feature: FreeGenerations.chat)),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                itemCount: _messages.length + (_waiting ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == _messages.length) return const _TypingBubble();
                  return _Bubble(
                    msg: _messages[i],
                    typing: _typingIndex == i,
                    onTyped: () => _typed(i),
                  );
                },
              ),
            ),
            if (_suggestions.isNotEmpty)
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: _suggestions.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => ActionChip(
                    label: Text(_suggestions[i]),
                    backgroundColor: const Color(0xFFEAF6F0),
                    side: BorderSide.none,
                    labelStyle: const TextStyle(
                        color: v3Green, fontWeight: FontWeight.w800, fontSize: 13),
                    onPressed: () => _send(_suggestions[i]),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: InputDecoration(
                        hintText: 'Ask ${_ctx.companionName} anything…',
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: v3Green,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Send',
                      onPressed: _waiting ? null : () => _send(_input.text),
                      icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.msg, this.typing = false, this.onTyped});

  final _Msg msg;

  /// Reveal the text letter by letter, then call [onTyped].
  final bool typing;
  final VoidCallback? onTyped;

  @override
  Widget build(BuildContext context) {
    final kalo = msg.fromKalo;
    return Align(
      alignment: kalo ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        decoration: BoxDecoration(
          color: kalo ? Colors.white : v3Green,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(kalo ? 4 : 18),
            bottomRight: Radius.circular(kalo ? 18 : 4),
          ),
          boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 8)],
        ),
        child: _TypedText(
          text: msg.text,
          animate: typing,
          onDone: onTyped,
          style: TextStyle(
            fontSize: 14.5,
            height: 1.35,
            color: kalo ? v3Ink : Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Shows [text] letter by letter when [animate] is on. The hidden rest is laid
/// out invisibly, so the bubble keeps its final size while it types.
class _TypedText extends StatefulWidget {
  const _TypedText({
    required this.text,
    required this.animate,
    required this.style,
    this.onDone,
  });

  final String text;
  final bool animate;
  final TextStyle style;
  final VoidCallback? onDone;

  @override
  State<_TypedText> createState() => _TypedTextState();
}

class _TypedTextState extends State<_TypedText> {
  Timer? _timer;
  int _shown = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.animate) {
      _shown = widget.text.length;
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _shown = widget.text.length;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone?.call());
      return;
    }
    _timer = Timer.periodic(const Duration(milliseconds: 20), (t) {
      if (!mounted) return;
      final next = (_shown + 2).clamp(0, widget.text.length);
      setState(() => _shown = next);
      if (next >= widget.text.length) {
        t.cancel();
        widget.onDone?.call();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.text.substring(0, _shown);
    final rest = widget.text.substring(_shown);
    return Text.rich(
      TextSpan(
        style: widget.style,
        children: [
          TextSpan(text: shown),
          TextSpan(text: rest, style: const TextStyle(color: Color(0x00000000))),
        ],
      ),
      key: ValueKey(_shown >= widget.text.length ? 'typed-done' : 'typing-text'),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const ValueKey('kalo-typing'),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Text('…',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: v3Muted)),
      ),
    );
  }
}
