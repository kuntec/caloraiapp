import 'package:calorai/screens/v3/onboarding/flow/animated_speech_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {bool reduce = false}) => MaterialApp(
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: c!,
      ),
      home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
    );

void main() {
  const text = 'Hello world';

  testWidgets('reveals progressively: 120 ms start then 30 ms per character',
      (tester) async {
    await tester.pumpWidget(_host(const TypewriterText(text: text)));

    expect(find.text('H'), findsNothing, reason: 'nothing before the start delay');
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('H'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.text('He'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.text('Hel'), findsOneWidget);

    // Let it finish so no timer is left pending.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('completes and reports onDone exactly once', (tester) async {
    final done = <String>[];
    await tester.pumpWidget(_host(TypewriterText(text: text, onDone: done.add)));
    await tester.pump(const Duration(seconds: 3));
    // The visible text plus the invisible height reservation.
    expect(find.text(text), findsNWidgets(2));
    expect(done, [text]);
    await tester.pump(const Duration(seconds: 1));
    expect(done, [text]);
  });

  testWidgets('tap finishes typing immediately', (tester) async {
    final done = <String>[];
    await tester.pumpWidget(_host(TypewriterText(text: text, onDone: done.add)));
    await tester.pump(const Duration(milliseconds: 130));
    expect(find.text('H'), findsOneWidget, reason: 'mid-typing');

    await tester.tap(find.byType(TypewriterText));
    await tester.pump();
    expect(find.text('H'), findsNothing, reason: 'skipped to the end');
    expect(done, [text]);
  });

  testWidgets('no timer is left after dispose', (tester) async {
    final done = <String>[];
    await tester.pumpWidget(_host(TypewriterText(text: text, onDone: done.add)));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.pumpWidget(const SizedBox());
    // Advancing time after dispose must not fire the callback.
    await tester.pump(const Duration(seconds: 3));
    expect(done, isEmpty);
  });

  testWidgets('changing the text restarts typing', (tester) async {
    await tester.pumpWidget(_host(const TypewriterText(text: 'Hi')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Hi'), findsNWidgets(2));

    await tester.pumpWidget(_host(const TypewriterText(text: 'Yo!')));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Y'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('reduced motion shows the full text at once', (tester) async {
    final done = <String>[];
    await tester.pumpWidget(_host(
      TypewriterText(text: text, onDone: done.add),
      reduce: true,
    ));
    await tester.pump();
    expect(find.text(text), findsNWidgets(2));
    expect(done, [text]);
  });

  testWidgets('speech bubble stretches to full width', (tester) async {
    await tester.pumpWidget(_host(const SizedBox(
      width: 320,
      child: AnimatedSpeechBubble(text: text),
    ), reduce: true));
    await tester.pump();
    final size = tester.getSize(find.byKey(const ValueKey('speech-bubble-surface')));
    expect(size.width, closeTo(320, 0.5));
  });
}
