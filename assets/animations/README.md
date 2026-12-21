# Kalo mascot animations

Twenty-six vector Lottie animations of Kalo, the CalorAI avocado: sixteen full-body ones (512 × 512), four that peek in from the edge of the screen (300 × 400), and six close-up avatars for small sizes (240 × 240). All run at 60 fps on a transparent background and contain no images, only vector shapes.

| File | Covers | Length | Playback | What happens |
|---|---|---|---|---|
| `idle.json` | Idle | 4.0 s | loop | Two slow breaths, a weight shift, a glance, a blink. |
| `waving.json` | Waving | 2.0 s | loop | A continuous, friendly hello wave with a body sway. |
| `scanning.json` | Food scanning | 3.0 s | loop | Holds the camera; orange focus brackets lock on, a beam sweeps, shutter flash and wink. |
| `processing.json` | AI processing | 2.0 s | loop | Three glowing orange dots orbit above the head; sparkles blink; eyes follow the work. |
| `talking.json` | Talking | 3.0 s | loop | Speaking lip shapes, nods, an explaining open hand. |
| `success.json` | Celebration | 2.5 s | once | Crouch, jump with fists up, confetti, lands into a thumbs-up wink. Hold the last frame. |
| `happy.json` | Celebration | 2.0 s | loop | Two springy hops with arms up, happy eyes, sparkles. |
| `eating.json` | Eating | 2.0 s | loop | Holds a salad bowl, spoons a bite, chews happily. |
| `drinking.json` | Drinking | 3.0 s | loop | Lifts a juice glass, sips through the straw (juice rises in it), then a happy "ahh". |
| `walking.json` | Walking | 1.0 s | loop | Cheerful walk in place: bob, sway, arm swing, foot lifts, dust puffs. |
| `workout.json` | Workout | 2.0 s | loop | Two overhead dumbbell presses with an effort face and a sweat drop. |
| `dancing.json` | Dancing | 2.0 s | loop | Hip bounce on the beat (120 BPM), disco-point arm swaps, floating music notes. |
| `sleeping.json` | Sleeping | 4.0 s | loop | Dozing on its feet, slow deep breaths, Zzz rising. |
| `thinking.json` | (extra) | 4.0 s | loop | Index finger on the cheek, eyes drift, thought cloud with rippling dots. |
| `welcome.json` | (extra) | 3.5 s | once | Leaps in from below the frame, lands, waves, winks. Ends in the idle pose. |
| `goodbye.json` | (extra) | 3.0 s | once (loop-safe) | Gentle wave with a head tilt and a floating heart. Starts and ends in the idle pose. |

Sizes are 45–84 KB of raw JSON and 3.4–5.5 KB gzipped.

## Close-up avatars (chat bubble)

The onboarding chat bubble shows Kalo at 68 px. At that size a full-body clip shrinks the face to a few pixels and props turn into blobs. Each `avatar_*` file frames the matching full clip from head to chest (about 2.2× closer), so the eyes, mouth and props read at 68 px. The motion is the same as the full clip.

| File | Same motion as | Notes |
|---|---|---|
| `avatar_idle.json` | `idle` | breathing, glance, blink |
| `avatar_talking.json` | `talking` | lip shapes; the explaining hand peeks in at the side |
| `avatar_happy.json` | `happy` | the camera follows the hops; arms flash up at the edges; no sparkles |
| `avatar_thinking.json` | `thinking` | finger on the cheek; the thought cloud is left out (too small to read) |
| `avatar_eating.json` | `eating` | bowl and spoon in frame |
| `avatar_drinking.json` | `drinking` | glass and straw in frame |

All loop. They are built as one precomp layer that crops the full clip, which Flutter's `lottie` package renders and clips correctly. The body is cut at the bottom edge like a bust; wrap the widget in `ClipOval` if you want a round avatar. The preview page shows each one next to the full-body clip at 68 px.

## Screen-edge set (form completion)

Four 300 × 400 files that work together. Kalo stands at the right edge of the phone screen, partly cut off by it, and reacts to what the user does:

| File | Playback | When to play it |
|---|---|---|
| `side_enter.json` | once, 1.0 s | When the screen or form opens: Kalo hops in from the right edge and peeks at the form. |
| `side_watch.json` | loop, 4.0 s | While the user fills the form: reads along the fields, nods, glances up and smiles. |
| `side_complete.json` | once, 2.1 s | When the form is complete: a hop, a thumbs-up and a wink, then Kalo hops off the edge. |
| `side_exit.json` | once, 0.8 s | If the user cancels or leaves: Kalo hops off without the thumbs-up. |

`side_enter` ends on the exact pose `side_watch` starts from, and `side_complete` and `side_exit` start from it too, so switching between them never jumps.

Align the widget to the bottom-right of the screen. For the left edge, mirror it with `Transform.flip(flipX: true, child: ...)`. Both lottie-web and the Flutter `lottie` package clip to the composition bounds, so the part of Kalo past the edge is hidden.

A Flutter sketch of the flow (untested; adapt to your state management):

```dart
class EdgeKalo extends StatefulWidget {
  const EdgeKalo({super.key, required this.formDone, this.cancelled = false});
  final bool formDone;   // set true when the last field is valid
  final bool cancelled;  // set true if the user backs out
  @override
  State<EdgeKalo> createState() => _EdgeKaloState();
}

class _EdgeKaloState extends State<EdgeKalo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  String _clip = 'side_enter';

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((status) {
      if (status == AnimationStatus.completed && _clip == 'side_enter') {
        _show(widget.formDone ? 'side_complete' : 'side_watch');
      }
    });
  }

  @override
  void didUpdateWidget(EdgeKalo old) {
    super.didUpdateWidget(old);
    if (_clip != 'side_watch') return;
    if (widget.formDone && !old.formDone) _show('side_complete');
    if (widget.cancelled && !old.cancelled) _show('side_exit');
  }

  void _show(String clip) => setState(() => _clip = clip);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.bottomRight,
        child: Lottie.asset(
          'assets/animations/$_clip.json',
          key: ValueKey(_clip),
          controller: _c,
          width: 150,
          onLoaded: (composition) {
            _c.duration = composition.duration;
            _clip == 'side_watch' ? _c.repeat() : _c.forward(from: 0);
          },
        ),
      );
}
```

The preview page has a working phone mock of this flow: fill the three fields and the thumbs-up plays, or press Cancel.

Held props are drawn in vector like Kalo: a salad bowl and spoon (eating), a juice glass with a straw (drinking), orange dumbbells (workout) and the camera (scanning). The glass and dumbbells stay level while the arm moves, so they never tilt unnaturally.

## Preview

Open `preview/index.html` directly in a browser; it does not need a server. It has play/pause, replay, a frame scrubber, 0.25×–2× speed, a loop toggle, transparent/light/white/dark grounds, live thumbnails of all twenty, and a phone mock that runs the screen-edge flow from a real form. Keys: <kbd>Space</kbd> play/pause, <kbd>R</kbd> replay, <kbd>←</kbd>/<kbd>→</kbd> step a frame, <kbd>N</kbd>/<kbd>P</kbd> next/previous animation, <kbd>1</kbd>–<kbd>9</kbd> pick one of the first nine.

`preview/lottie.min.js` is lottie-web 5.13.0 (MIT). `preview/animations.js` is generated: it inlines every JSON file so the page works from `file://`.

## Using them in Flutter

Nothing in the app was changed. To use the files you need to do two things.

1. In `pubspec.yaml`, add the dependency and register the folder:

   ```yaml
   dependencies:
     lottie: ^3.3.3

   flutter:
     assets:
       - assets/animations/
   ```

   A folder entry only bundles the files directly inside it, so `preview/` and `source/` stay out of the app.

2. Play them:

   ```dart
   Lottie.asset('assets/animations/idle.json', width: 220, repeat: true);
   Lottie.asset('assets/animations/success.json', width: 220, repeat: false); // holds the thumbs-up
   ```

   Use `repeat: false` for `welcome` and `success`. `welcome` ends on the same pose `idle` starts from, so you can switch to `idle` when it completes (`onLoaded` + an `AnimationController`, or `Lottie.asset(..., controller: c)` and listen for `AnimationStatus.completed`).

All twenty-six files were loaded and rendered with `lottie` 3.3.3 on Flutter 3.38. There were no parser warnings, and the frames matched the lottie-web renders.

Layers and groups have readable names, so `ValueDelegate` key paths work. For example, `ValueDelegate.color(['Flesh', 'Flesh', '**'], ...)` or `['Blush', '**']`.

## How the mascot was vectorised

The only source art is the raster GIFs in `assets/images/` (`Capture.gif`, `Mixing.gif`, `Running.gif`). Tracing them automatically was not usable: the art has painterly gradients and texture, and every frame has a camera, a bowl or arms covering the body, so no frame shows a clean front pose. A trace would also produce hundreds of unrigged paths per frame.

Instead, Kalo was redrawn as clean vectors measured from the GIFs:

- **Colours** were sampled from the frames (skin greens, lime flesh, brown pit, salmon blush, green sneakers with white toe caps).
- **Body silhouette**: a bezier egg least-squares fitted to the measured outline of `Capture.gif` frame 47, within about 2 source pixels on average.
- **Face, limbs and shoes** were placed from measurements of the same frame. Eye spacing, the blush and the smile line follow the source.

The result keeps Kalo's design, proportions and palette in a flat-vector finish. The GIFs' soft painted shading and texture are simplified to gradients.

## The rig

```
Root (null, ground point)  ── scale 83%, carries jumps
├── Body (null, pivot at the hips: lean, bob, squash/stretch)
│   ├── Skin · Flesh (+pit) · Face (null, eye line)
│   │       └── Eye/Pupil L·R, Happy L·R (^ ^ eyes), Brow L·R, Mouth (path morph + tongue matte), Blush
│   ├── L/R Shoulder (null) → Elbow (null) → Wrist (null)   each bone: fill layer + outline layer
│   └── Camera (scanning only)
├── Leg L/R (path follows the hips, so a squash compresses the legs)
└── Shoe L/R (pivot at the ankle)
```

- Every joint pivots on its anatomical anchor: shoulders, elbows, wrists, hips, ankles, eye centres and the mouth centre.
- Each arm's fill layers sit above all of its outline layers, so the elbow and wrist read as one continuous limb with no seams.
- An arm that works in front of the body (camera, bowl, spoon, glass, finger on the cheek) is drawn whole and on top: its rounded shoulder sits on the skin band at the body's side, so it never disappears under the dark green rim. (`Mascot(rim="shoulder" | "side")` can still tuck an arm root under a masked copy of the rim, but no animation uses it now.)
- At rest the arms hang almost straight, a little away from the body, and the hand is seen edge-on: a narrow mitten with the fingers together pointing down and the thumb on the inner side, as a relaxed hand looks. Each arm key holds the hand's current pose, so a hand never slowly morphs between poses across a long move.
- Hand poses (`relaxed`, `open`, `fist`, `grip`, `point`, `thumb`) are path morphs with matched vertex counts. So are the mouth shapes (`smile`, `wide`, `grin`, `big`, `o`, `hmm`). The palm is drawn on top of the finger roots, and each finger has its own outline, so the fingers stay separate instead of merging into a mitten.
- Features used: shape layers, null parenting, gradients (including alpha stops), one track matte, one layer mask, and split position on the confetti. Nothing else: no expressions, effects, text, images or merge paths.

## Rebuilding

Everything above is generated by one dependency-free script:

```
python assets/animations/source/build_mascot.py            # all twenty-six + preview bundle
python assets/animations/source/build_mascot.py idle happy # a subset
```

Timing, poses and expressions for each animation live in the `anim_*` functions. Change them there and re-run the script; don't hand-edit the JSON.
