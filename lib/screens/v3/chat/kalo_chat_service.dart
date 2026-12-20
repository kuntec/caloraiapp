import 'dart:convert';

import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/onboarding/flow/plan_calculator.dart';
import 'package:calorai/screens/v3/onboarding/flow/profile_mapping.dart';
import 'package:calorai/screens/v3/state/v3_home_controller.dart';
import 'package:calorai/services/free_generations.dart';
import 'package:calorai/screens/v3/widgets/kalo_name.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// What Kalo knows about the user, read from the saved onboarding plan.
class KaloChatContext {
  const KaloChatContext({
    this.companionName = 'Kalo',
    this.userName = '',
    this.goal = '',
    this.calories,
    this.proteinG,
    this.targetKg,
    this.reachDate,
  });

  final String companionName;

  /// The user's first name, or empty.
  final String userName;

  /// First name for greetings: "Sara" or an empty string.
  String get firstName {
    final t = userName.trim();
    return t.isEmpty ? '' : t.split(RegExp(r'\s+')).first;
  }

  /// lose | maintain | gain, or empty when unknown.
  final String goal;
  final int? calories;
  final int? proteinG;
  final int? targetKg;
  final DateTime? reachDate;

  static Future<KaloChatContext> load() async {
    final prefs = await SharedPreferences.getInstance();
    return fromPrefs(prefs);
  }

  /// Builds the context from saved values. The calorie target the Home screen
  /// shows (the account's) wins over the plan worked out during sign-up, so
  /// Kalo never quotes a different number. When the two differ, the goal date
  /// and goal weight of the sign-up plan no longer match that target, so they
  /// are left out instead of being quoted next to it.
  static KaloChatContext fromPrefs(SharedPreferences prefs) {
    final planKcal = prefs.getInt(kPlanCalories);
    final accountKcal = prefs.getInt(V3HomeController.calorieGoalCacheKey);
    final samePlan = planKcal == null || accountKcal == null || planKcal == accountKcal;
    return KaloChatContext(
      companionName: prefs.getString(KaloName.prefsKey) ?? KaloName.value,
      userName: prefs.getString(kUserName) ?? '',
      goal: prefs.getString(kPlanGoal) ?? '',
      calories: accountKcal ?? planKcal,
      proteinG: samePlan ? prefs.getInt(kPlanProtein) : null,
      targetKg: samePlan ? prefs.getInt(kPlanTargetKg) : null,
      reachDate: samePlan ? DateTime.tryParse(prefs.getString(kPlanReachDate) ?? '') : null,
    );
  }
}

/// One answer from Kalo plus quick replies to offer next.
class KaloReply {
  const KaloReply(this.text, {this.suggestions = const [], this.counted = false});

  final String text;
  final List<String> suggestions;

  /// True when the server answered on-topic, which uses up one free message.
  final bool counted;
}

/// The seam for the real assistant. The app talks to this interface only;
/// swap [LocalKaloChatService] for one that calls the backend chat endpoint
/// when it exists.
abstract class KaloChatService {
  Future<KaloReply> reply(String message, KaloChatContext context);
}

/// Quick replies shown when the chat opens.
const List<String> kKaloStarters = [
  'How am I doing?',
  'What should I eat today?',
  'Protein tips',
  'Help me stay on track',
];

/// Offline stand-in: short, goal-aware answers chosen by keyword.
class LocalKaloChatService implements KaloChatService {
  const LocalKaloChatService({this.delay = const Duration(milliseconds: 900)});

  final Duration delay;

  @override
  Future<KaloReply> reply(String message, KaloChatContext context) async {
    await Future<void>.delayed(delay);
    return localReplyFor(message, context);
  }
}

/// `POST ai/chat`: the chat endpoint (the backend needs to provide it).
const String _chatUrl = "${APIResource.BASE_URL}ai/chat";

/// Server error codes whose message is meant for the user.
const Set<String> kShownServerCodes = {'CHAT_LIMIT', 'CHAT_CEILING', 'PREMIUM_REQUIRED'};

/// Asks the backend (`POST ai/chat`). Keeps the last turns so the answers
/// follow the conversation. If the backend has no chat, is offline or fails,
/// the offline [fallback] answers, so the chat always works. A daily-limit or
/// Premium message from the server is shown as Kalo's answer.
String _localDay([DateTime? now]) {
  final d = now ?? DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

class ApiKaloChatService implements KaloChatService {
  ApiKaloChatService({
    http.Client? client,
    Future<String> Function()? tokenProvider,
    this.fallback = const LocalKaloChatService(delay: Duration(milliseconds: 400)),
  })  : _client = client ?? http.Client(),
        _token = tokenProvider ?? _savedToken;

  final http.Client _client;
  final Future<String> Function() _token;
  final KaloChatService fallback;
  final List<Map<String, String>> _history = [];

  static Future<String> _savedToken() async =>
      (await SharedPreferences.getInstance()).getString('token') ?? '';

  @override
  Future<KaloReply> reply(String message, KaloChatContext context) async {
    try {
      final token = await _token();
      if (token.isEmpty) return fallback.reply(message, context);
      final res = await _client
          .post(
            Uri.parse(_chatUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'message': message,
              'history': _history,
              'companionName': context.companionName,
              // The phone's own day: the server's UTC day can be a day behind or ahead.
              'date': _localDay(),
            }),
          )
          .timeout(const Duration(seconds: 25));

      if (res.statusCode == 200) {
        final data = (jsonDecode(res.body) as Map<String, dynamic>)['data'];
        final text = data is Map ? data['reply']?.toString() ?? '' : '';
        if (text.isNotEmpty) {
          final suggestions = [
            for (final s in (data['suggestions'] as List? ?? const []))
              if (s is String && s.trim().isNotEmpty) s,
          ];
          _history
            ..add({'role': 'user', 'content': message})
            ..add({'role': 'assistant', 'content': text});
          if (_history.length > 16) _history.removeRange(0, _history.length - 16);
          return KaloReply(text, suggestions: suggestions, counted: data is Map && data['onTopic'] != false);
        }
      } else if (FreeGenerations.isLimitResponse(res)) {
        // The 3 free messages are used up: the chat screen opens the paywall.
        throw FreeLimitReached(FreeGenerations.chat);
      } else if (res.statusCode == 429 || res.statusCode == 402) {
        // Only the server's own messages about the user's limits are shown
        // (daily limit, Premium needed). Any other failure, like the AI
        // provider being down, falls through to the offline answer.
        final body = jsonDecode(res.body);
        final code = body is Map ? body['code']?.toString() : null;
        final text = body is Map ? body['message']?.toString() : null;
        if (kShownServerCodes.contains(code) && text != null && text.isNotEmpty) {
          return KaloReply(text);
        }
      }
    } on FreeLimitReached {
      rethrow;
    } catch (_) {
      // Offline, a timeout or a bad answer: fall through to the offline replies.
    }
    return fallback.reply(message, context);
  }
}

/// Pure so it can be tested. Matches on lower-case keywords.
KaloReply localReplyFor(String message, KaloChatContext c) {
  final m = message.toLowerCase();
  bool has(List<String> words) => words.any(m.contains);

  final kcal = c.calories;
  final goalWord = switch (c.goal) {
    'lose' => 'lose weight',
    'gain' => 'gain weight',
    'maintain' => 'maintain your weight',
    _ => 'reach your goal',
  };

  if (has(['hello', 'hi ', 'hey']) || m.trim() == 'hi') {
    return KaloReply(
      "Hi${c.firstName.isEmpty ? '' : ' ${c.firstName}'}! I'm ${c.companionName}. I can help you plan meals, understand your "
      'targets and stay consistent. What would you like to know?',
      suggestions: kKaloStarters,
    );
  }
  if (has(['how am i', 'progress', 'doing'])) {
    final plan = kcal == null
        ? 'Log your meals today and I can tell you how the day is going.'
        : 'Your daily target is about $kcal kcal'
            '${c.targetKg != null && c.reachDate != null && c.goal != 'maintain' ? ', and at this pace you would reach ${c.targetKg} kg by ${formatPlanDate(c.reachDate!)}' : ''}.';
    return KaloReply(
      'To $goalWord, steady days beat perfect days. $plan',
      suggestions: const ['What should I eat today?', 'Protein tips'],
    );
  }
  if (has(['eat', 'meal', 'food', 'dinner', 'lunch', 'breakfast', 'hungry'])) {
    final budget = kcal == null ? 'your target' : 'about $kcal kcal';
    return KaloReply(
      'Aim to spread $budget over 3 meals. Start each plate with a protein, add '
      'vegetables, then a smart carb. You can also generate a full meal plan in '
      'the Meal Plan tab.',
      suggestions: const ['Protein tips', 'How am I doing?'],
    );
  }
  if (has(['protein'])) {
    final g = c.proteinG == null ? 'a palm-sized portion per meal' : 'about ${c.proteinG} g a day';
    return KaloReply(
      'Protein keeps you full and protects muscle. Aim for $g: eggs, yoghurt, '
      'lentils, chicken or fish are easy picks.',
      suggestions: const ['What should I eat today?'],
    );
  }
  if (has(['water', 'hydrat', 'drink'])) {
    return const KaloReply(
      'A glass of water with each meal and one when you wake up is an easy '
      'start. Your Home screen tracks it for you.',
      suggestions: ['Help me stay on track'],
    );
  }
  if (has(['workout', 'exercise', 'gym', 'run', 'walk'])) {
    return const KaloReply(
      'Even a 20-minute walk after a meal helps. Log it in the Exercise tab and '
      "I'll count the calories you burn.",
      suggestions: ['How am I doing?'],
    );
  }
  if (has(['track', 'motivat', 'stay', 'cheat', 'craving', 'sweet'])) {
    return const KaloReply(
      'Cravings are normal. Try a glass of water first, then pick a smaller '
      'portion of what you want. One treat does not undo a week.',
      suggestions: ['What should I eat today?', 'How am I doing?'],
    );
  }
  return KaloReply(
    "I'm still learning, but I can help with meals, protein, water, workouts "
    'and your daily target. Try one of these.',
    suggestions: kKaloStarters,
  );
}
