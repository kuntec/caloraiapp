import 'dart:io';

import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the registry lists the 20 distinct clips from the animations folder', () {
    expect(KaloClip.values.length, 20);
    final files = KaloClip.values.map((c) => c.file).toSet();
    expect(files.length, 20, reason: 'every clip maps to its own file');
    for (final clip in KaloClip.values) {
      expect(File(clip.asset).existsSync(), isTrue, reason: clip.asset);
    }
  });

  test('loop and once playback match the README', () {
    final loops = KaloClip.values.where((c) => c.loops).map((c) => c.file).toSet();
    expect(loops, {
      'idle', 'talking', 'happy', 'waving', 'scanning', 'processing', 'eating',
      'drinking', 'walking', 'workout', 'dancing', 'sleeping', 'thinking',
      'side_watch',
    });
    final once = KaloClip.values.where((c) => !c.loops).map((c) => c.file).toSet();
    expect(once, {'welcome', 'success', 'goodbye', 'side_enter', 'side_complete', 'side_exit'});
  });

  test('the four screen-edge clips are the only edge clips', () {
    final edge = KaloClip.values.where((c) => c.isEdge).map((c) => c.file).toSet();
    expect(edge, {'side_enter', 'side_watch', 'side_complete', 'side_exit'});
  });

  test('every clip parses as a Lottie composition with a positive duration', () async {
    for (final clip in KaloClip.values) {
      final bytes = File(clip.asset).readAsBytesSync();
      final composition = await LottieComposition.fromBytes(bytes);
      expect(composition.duration.inMilliseconds, greaterThan(0), reason: clip.asset);
    }
  });

  test('the cache parses each clip once', () async {
    KaloCompositions.clear();
    final first = KaloCompositions.load(KaloClip.idle);
    final second = KaloCompositions.load(KaloClip.idle);
    expect(identical(first, second), isTrue);
    await precacheKaloClips(KaloClip.values.take(3));
    expect(KaloCompositions.parsedCount, 3);
    await first;
    KaloCompositions.clear();
  });
}
