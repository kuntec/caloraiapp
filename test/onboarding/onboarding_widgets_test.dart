import 'package:calorai/l10n/app_localizations.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/answer_card.dart';
import 'package:calorai/screens/v3/onboarding/cta_button.dart';
import 'package:calorai/screens/v3/onboarding/kalo_bubble.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:calorai/screens/v3/onboarding/segmented_progress.dart';
import 'package:calorai/screens/v3/onboarding/wheel_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Widget app(Widget home, {bool reduce = false}) => MaterialApp(
      theme: v3Theme(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: child!,
      ),
      home: Scaffold(body: Center(child: home)),
    );

void main() {
  group('SegmentedProgress', () {
    List<double> factors(WidgetTester t) => t
        .widgetList<FractionallySizedBox>(find.byType(FractionallySizedBox))
        .map((f) => f.widthFactor!)
        .toList();

    testWidgets('fills segments from a fractional value and animates changes',
        (tester) async {
      await tester.pumpWidget(app(const SizedBox(
        width: 300,
        child: SegmentedProgress(segments: 3, value: 1.5),
      )));
      expect(factors(tester), [1.0, 0.5, 0.0]);

      await tester.pumpWidget(app(const SizedBox(
        width: 300,
        child: SegmentedProgress(segments: 3, value: 2.0),
      )));
      await tester.pump(const Duration(milliseconds: 500));
      expect(factors(tester), [1.0, 1.0, 0.0]);
    });
  });

  group('OnboardingCta', () {
    testWidgets('disabled CTA ignores taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(app(OnboardingCta(
        label: 'Go',
        enabled: false,
        onPressed: () => taps++,
      )));
      await tester.tap(find.text('Go'));
      await tester.pump();
      expect(taps, 0);
      expect(find.text('Go'), findsOneWidget);
    });

    testWidgets('enabled CTA fires onPressed', (tester) async {
      var taps = 0;
      await tester.pumpWidget(app(OnboardingCta(
        label: 'Go',
        enabled: true,
        onPressed: () => taps++,
      )));
      await tester.tap(find.text('Go'));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('loading shows a spinner instead of the label and ignores taps',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(app(OnboardingCta(
        label: 'Go',
        enabled: true,
        loading: true,
        onPressed: () => taps++,
      )));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Go'), findsNothing);
      await tester.tap(find.byType(CircularProgressIndicator));
      await tester.pump();
      expect(taps, 0);
    });
  });

  group('AnswerCard', () {
    testWidgets('fires onTap and exposes button semantics', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(app(AnswerCard(
        label: 'Female',
        subtitle: 'Option',
        icon: Icons.female_rounded,
        selected: false,
        onTap: () => taps++,
      )));
      await tester.tap(find.text('Female'));
      await tester.pump();
      expect(taps, 1);
      expect(
        tester.getSemantics(find.byType(AnswerCard)),
        matchesSemantics(
          label: 'Female',
          isButton: true,
          isSelected: false,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('selected card reports selected semantics', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(app(AnswerCard(
        label: 'Male',
        selected: true,
        onTap: () {},
      )));
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester.getSemantics(find.byType(AnswerCard)),
        matchesSemantics(
          label: 'Male',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });
  });

  group('AnswerCard with emoji', () {
    testWidgets('renders the emoji and lays out a long label at 1.3 text scale',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: v3Theme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: AnswerCard(
              label: 'Build a healthy relationship with food',
              emoji: '🥦',
              multi: true,
              selected: false,
              onTap: () {},
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('🥦'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('🥦')).style?.fontSize,
        24,
      );
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('WheelPicker', () {
    testWidgets('reports index changes when dragged', (tester) async {
      final changed = <int>[];
      await tester.pumpWidget(app(WheelPicker(
        items: List.generate(10, (i) => '$i'),
        initialIndex: 0,
        width: 100,
        onChanged: changed.add,
      )));
      await tester.drag(find.byType(ListWheelScrollView), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(changed, isNotEmpty);
      expect(changed.first, greaterThan(0));
    });
  });

  group('KaloBubble', () {
    const text = 'Hi, I am Kalo. What should I call you?';
    final surface = find.byKey(const ValueKey('kalo-bubble-surface'));

    testWidgets('typewriter completes and calls onTypingDone exactly once',
        (tester) async {
      var done = 0;
      await tester.pumpWidget(app(KaloBubble(
        text: text,
        onTypingDone: () => done++,
      )));
      await tester.pump();
      expect(done, 0);
      await tester.pump(const Duration(seconds: 3));
      expect(done, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(done, 1);
    });

    testWidgets('bubble size does not change while typing', (tester) async {
      await tester.pumpWidget(app(const KaloBubble(text: text)));
      await tester.pump();
      final initial = tester.getSize(surface);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.getSize(surface), initial);
      await tester.pump(const Duration(seconds: 3));
      expect(tester.getSize(surface), initial);
    });

    testWidgets('tap completes typing instantly', (tester) async {
      var done = 0;
      await tester.pumpWidget(app(KaloBubble(
        text: text,
        onTypingDone: () => done++,
      )));
      await tester.pump(const Duration(milliseconds: 100));
      expect(done, 0);
      await tester.tap(surface);
      await tester.pump();
      expect(done, 1);
      await tester.pump(const Duration(seconds: 3));
      expect(done, 1);
    });

    testWidgets('reduce motion shows full text and notifies', (tester) async {
      var done = 0;
      await tester.pumpWidget(app(
        KaloBubble(text: text, onTypingDone: () => done++),
        reduce: true,
      ));
      await tester.pump();
      await tester.pump();
      expect(done, 1);
      expect(find.textContaining('Kalo'), findsWidgets);
    });
  });

  group('Stagger', () {
    testWidgets('fades and slides in after its delay', (tester) async {
      await tester.pumpWidget(app(const Stagger(
        index: 1,
        child: Text('item'),
      )));
      final opacityFinder = find.descendant(
        of: find.byType(Stagger),
        matching: find.byType(Opacity),
      );
      expect(tester.widget<Opacity>(opacityFinder).opacity, 0);
      // The first frame only starts the ticker; a second frame advances it.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.widget<Opacity>(opacityFinder).opacity, 1);
    });

    testWidgets('shows immediately with reduce motion', (tester) async {
      await tester.pumpWidget(app(
        const Stagger(index: 3, child: Text('item')),
        reduce: true,
      ));
      expect(find.text('item'), findsOneWidget);
      expect(
        find.ancestor(of: find.text('item'), matching: find.byType(Opacity)),
        findsNothing,
      );
    });

    testWidgets('cancels its timer when disposed', (tester) async {
      await tester.pumpWidget(app(const Stagger(index: 3, child: Text('x'))));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });
  });
}
