import 'dart:convert';

import 'package:calorai/screens/v3/chat/kalo_chat_screen.dart';
import 'package:calorai/screens/v3/chat/kalo_chat_service.dart';
import 'package:calorai/services/free_generations.dart';
import 'package:calorai/screens/v3/widgets/kalo_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeService implements KaloChatService {
  @override
  Future<KaloReply> reply(String message, KaloChatContext context) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return KaloReply('You said: $message', suggestions: const ['Protein tips']);
  }
}

void main() {
  apiServiceTests();
  const ctx = KaloChatContext(
    companionName: 'Pip', goal: 'lose', calories: 1850, proteinG: 120,
    targetKg: 68, reachDate: null,
  );

  group('KaloChatContext.fromPrefs', () {
    Future<SharedPreferences> prefsWith(Map<String, Object> v) async {
      SharedPreferences.setMockInitialValues(v);
      return SharedPreferences.getInstance();
    }

    test('the account target (what Home shows) wins over the sign-up plan', () async {
      final c = KaloChatContext.fromPrefs(await prefsWith({
        'ob_plan_calories': 1730,
        'cache_calorie_goal': 2000,
        'ob_plan_target_kg': 92,
        'ob_plan_reach_date': '2027-01-15T00:00:00.000',
      }));
      expect(c.calories, 2000);
      expect(c.targetKg, isNull, reason: 'the plan date belongs to the other target');
      expect(c.reachDate, isNull);
      final text = localReplyFor('how am i doing', c).text;
      expect(text, contains('2000'));
      expect(text, isNot(contains('1730')));
      expect(text, isNot(contains('92 kg')));
    });

    test('when both agree the plan details are kept', () async {
      final c = KaloChatContext.fromPrefs(await prefsWith({
        'ob_plan_calories': 1730,
        'cache_calorie_goal': 1730,
        'ob_plan_target_kg': 92,
        'ob_plan_reach_date': '2027-01-15T00:00:00.000',
      }));
      expect(c.calories, 1730);
      expect(c.targetKg, 92);
      expect(c.reachDate, isNotNull);
    });

    test('with only one of them, that one is used', () async {
      expect(KaloChatContext.fromPrefs(await prefsWith({'ob_plan_calories': 1730})).calories, 1730);
      expect(KaloChatContext.fromPrefs(await prefsWith({'cache_calorie_goal': 2000})).calories, 2000);
    });
  });

  group('localReplyFor', () {
    test('uses the plan numbers', () {
      expect(localReplyFor('what should I eat today', ctx).text, contains('1850'));
      expect(localReplyFor('protein tips', ctx).text, contains('120 g'));
      expect(localReplyFor('hello', ctx).text, contains('Pip'));
    });
    test('every reply offers a next step; unknown input falls back', () {
      for (final q in ['how am i doing', 'water', 'gym', 'cravings', 'zzz']) {
        expect(localReplyFor(q, ctx).suggestions, isNotEmpty, reason: q);
      }
      expect(localReplyFor('zzz', ctx).text, contains('still learning'));
    });
    test('works without a saved plan', () {
      expect(localReplyFor('how am i doing', const KaloChatContext()).text,
          contains('Log your meals'));
    });
  });

  testWidgets('the chat greets, sends a message and shows the reply', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: KaloChatScreen(service: _FakeService(), chatContext: ctx),
    ));
    await tester.pump();
    expect(find.textContaining("I'm Pip"), findsOneWidget);
    expect(find.text('How am I doing?'), findsOneWidget, reason: 'starter chips');

    await tester.enterText(find.byType(TextField), 'hello there');
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();
    expect(find.text('hello there'), findsOneWidget);
    expect(find.byKey(const ValueKey('kalo-typing')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('typing-text')), findsOneWidget,
        reason: 'the reply types out letter by letter');
    expect(find.text('Protein tips'), findsNothing, reason: 'chips wait for the typing');
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.text('You said: hello there'), findsOneWidget);
    expect(find.byKey(const ValueKey('typing-text')), findsNothing);
    expect(find.text('Protein tips'), findsOneWidget, reason: 'reply chips');
    expect(find.byKey(const ValueKey('kalo-typing')), findsNothing);
  });

  testWidgets('the greeting uses the first name when it is known', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: KaloChatScreen(
        service: _FakeService(),
        chatContext: const KaloChatContext(companionName: 'Pip', userName: 'Sara Khan'),
      ),
    ));
    await tester.pump();
    expect(find.textContaining("Hi Sara! I'm Pip"), findsOneWidget);
  });

  testWidgets('a Kalo toast shows its message', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showKaloToast(context, message: 'Water goal reached!'),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Water goal reached!'), findsOneWidget);
  });

  testWidgets('a failing service shows an apology instead of crashing', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: KaloChatScreen(service: _Failing(), chatContext: ctx),
    ));
    await tester.pump();
    await tester.tap(find.text('Protein tips'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining("couldn't answer"), findsOneWidget);
  });
}

class _Failing implements KaloChatService {
  @override
  Future<KaloReply> reply(String message, KaloChatContext context) =>
      Future.error(Exception('offline'));
}

class _Offline implements KaloChatService {
  @override
  Future<KaloReply> reply(String message, KaloChatContext context) async =>
      const KaloReply('offline answer');
}

void apiServiceTests() {
  group('ApiKaloChatService', () {
    const ctx = KaloChatContext(companionName: 'Pip');
    ApiKaloChatService make(MockClient client, {String token = 't'}) => ApiKaloChatService(
          client: client,
          tokenProvider: () async => token,
          fallback: _Offline(),
        );

    test('sends the message, the companion name and the history, and reads the reply', () async {
      final bodies = <Map<String, dynamic>>[];
      final service = make(MockClient((req) async {
        expect(req.headers['Authorization'], 'Bearer t');
        bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
        return http.Response(
            jsonEncode({'data': {'reply': 'Try eggs.', 'suggestions': ['More?', '']}}), 200);
      }));
      final first = await service.reply('what to eat?', ctx);
      expect(first.text, 'Try eggs.');
      expect(first.suggestions, ['More?']);
      await service.reply('and tomorrow?', ctx);
      expect(bodies[0]['companionName'], 'Pip');
      expect(bodies[0]['date'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')), reason: "the phone's own day");
      expect(bodies[0]['history'], isEmpty);
      expect((bodies[1]['history'] as List).length, 2, reason: 'the first turn is sent back');
    });

    test('the free-messages-used-up answer raises FreeLimitReached (the screen opens the paywall), not the offline answer', () async {
      final service = make(MockClient((_) async => http.Response(
          jsonEncode({'code': 'CHAT_LIMIT', 'limitReached': true, 'subscriptionRequired': true, 'feature': 'chat', 'message': 'You have used your 3 free messages.'}), 403)));
      await expectLater(service.reply('hi', ctx), throwsA(isA<FreeLimitReached>()));
    });

    test('only an on-topic server answer counts as a used message', () async {
      final onTopic = make(MockClient((_) async => http.Response(jsonEncode({'data': {'reply': 'Try eggs.', 'onTopic': true}}), 200)));
      expect((await onTopic.reply('what to eat?', ctx)).counted, isTrue);
      final offTopic = make(MockClient((_) async => http.Response(jsonEncode({'data': {'reply': 'I only help with food.', 'onTopic': false}}), 200)));
      expect((await offTopic.reply('capital of France?', ctx)).counted, isFalse);
      final offline = make(MockClient((_) async => throw Exception('offline')));
      expect((await offline.reply('hi', ctx)).counted, isFalse, reason: 'the offline answer costs nothing');
    });

    test('a daily-limit message from the server is shown as the answer', () async {
      final service = make(MockClient((_) async => http.Response(
          jsonEncode({'code': 'CHAT_LIMIT', 'message': 'You have used today\'s 5 messages.'}), 429)));
      expect((await service.reply('hi', ctx)).text, contains('5 messages'));
    });

    test('Premium-needed is shown too', () async {
      final service = make(MockClient((_) async => http.Response(
          jsonEncode({'code': 'PREMIUM_REQUIRED', 'message': 'Needs Premium or a trial.'}), 402)));
      expect((await service.reply('hi', ctx)).text, 'Needs Premium or a trial.');
    });

    test('the AI provider being down (no code, or 503) never shows its message', () async {
      for (final r in [
        http.Response(jsonEncode({'message': 'The AI service answered 429'}), 429),
        http.Response(jsonEncode({'message': 'The assistant is not available right now.'}), 503),
      ]) {
        final service = make(MockClient((_) async => r));
        expect((await service.reply('hi', ctx)).text, 'offline answer');
      }
    });

    test('no chat on the server, a failure or no token: the offline answer', () async {
      for (final client in [
        MockClient((_) async => http.Response('Not found', 404)),
        MockClient((_) async => http.Response('boom', 500)),
        MockClient((_) async => throw http.ClientException('offline')),
        MockClient((_) async => http.Response(jsonEncode({'data': {'reply': ''}}), 200)),
      ]) {
        expect((await make(client).reply('hi', ctx)).text, 'offline answer');
      }
      final noToken = make(MockClient((_) async => fail('must not call')), token: '');
      expect((await noToken.reply('hi', ctx)).text, 'offline answer');
    });
  });
}
