/// Kalo's Lottie clips (assets/animations/*.json). One value per file.
enum KaloClip {
  idle('idle', loops: true),
  talking('talking', loops: true),
  happy('happy', loops: true),
  waving('waving', loops: true),
  welcome('welcome', loops: false),
  scanning('scanning', loops: true),
  processing('processing', loops: true),
  success('success', loops: false),
  eating('eating', loops: true),
  drinking('drinking', loops: true),
  walking('walking', loops: true),
  workout('workout', loops: true),
  dancing('dancing', loops: true),
  sleeping('sleeping', loops: true),
  thinking('thinking', loops: true),
  goodbye('goodbye', loops: false),
  sideEnter('side_enter', loops: false, isEdge: true),
  sideWatch('side_watch', loops: true, isEdge: true),
  sideComplete('side_complete', loops: false, isEdge: true),
  sideExit('side_exit', loops: false, isEdge: true);

  const KaloClip(this.file, {required this.loops, this.isEdge = false});

  /// File name without extension.
  final String file;

  /// True for clips that repeat; false for clips that play once and hold.
  final bool loops;

  /// True for the 300 x 400 screen-edge clips.
  final bool isEdge;

  /// Frame used when frozen or in reduced motion (0..1 of the clip).
  double get posterProgress => 0.35;

  String get asset => 'assets/animations/$file.json';

  /// Playback rate for this clip at full size. The `success` hero runs at 30 Hz
  /// (its 48 confetti shapes are too costly for 60 fps); everything else is
  /// 60 Hz. Small widgets (width <= 120) use 30 Hz whatever the clip is; see
  /// [kaloEffectiveFps].
  int get preferredFps => this == KaloClip.success ? 30 : 60;
}
