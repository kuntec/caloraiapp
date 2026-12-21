import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_controller.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Provided around each step page by the scaffold. It tells the step content
/// whether its answers are top-aligned, and gives the probe what it needs to
/// measure the content's bottom edge for the companion's free band.
class CompanionScope extends InheritedWidget {
  const CompanionScope({
    super.key,
    required this.controller,
    required this.stepId,
    required this.topAlign,
    required super.child,
  });

  final OnboardingFlowController controller;
  final String stepId;

  /// Answers sit right under the bubble (companion steps) instead of centred.
  final bool topAlign;

  static CompanionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CompanionScope>();

  @override
  bool updateShouldNotify(CompanionScope oldWidget) =>
      controller != oldWidget.controller ||
      stepId != oldWidget.stepId ||
      topAlign != oldWidget.topAlign;
}

/// Measures the tight bounds of [child]'s visible content after every layout
/// and publishes them as `controller.companion.contentBounds` (relative to the
/// step area). Only the page that is on screen publishes, so a leaving page
/// never overwrites the measurement.
class CompanionContentProbe extends SingleChildRenderObjectWidget {
  const CompanionContentProbe({
    super.key,
    required this.controller,
    required this.stepId,
    required Widget child,
  }) : super(child: child);

  final OnboardingFlowController controller;
  final String stepId;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      CompanionProbeRender(controller, stepId);

  @override
  void updateRenderObject(BuildContext context, CompanionProbeRender renderObject) {
    renderObject
      ..controller = controller
      ..stepId = stepId;
  }
}

class CompanionProbeRender extends RenderProxyBox {
  CompanionProbeRender(this._controller, this._stepId);

  OnboardingFlowController _controller;
  String _stepId;
  bool _scheduled = false;

  set controller(OnboardingFlowController value) {
    if (identical(value, _controller)) return;
    _controller = value;
    markNeedsLayout();
  }

  set stepId(String value) {
    if (value == _stepId) return;
    _stepId = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    _schedule();
  }

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      _measure();
    });
  }

  /// Render types that paint something visible: text, fields, images, boxes
  /// with a colour or border, cards, custom paints and scrolling wheels.
  /// Pure layout boxes (padding, columns, spacers) are left out, so the
  /// union is the content itself, not the space it is laid out in.
  static bool paintsContent(RenderObject node) =>
      node is RenderParagraph ||
      node is RenderEditable ||
      node is RenderImage ||
      node is RenderDecoratedBox ||
      node is RenderPhysicalModel ||
      node is RenderPhysicalShape ||
      node is RenderCustomPaint ||
      node is RenderViewportBase;

  /// Union of the visible content boxes below this probe, in global px. Null
  /// when nothing visible is laid out (then the probe's own box is used).
  Rect? tightBoundsGlobal() {
    Rect? acc;
    void visit(RenderObject node) {
      if (node is RenderBox &&
          node.hasSize &&
          node.size.width > 0 &&
          node.size.height > 0 &&
          paintsContent(node)) {
        final r = node.localToGlobal(Offset.zero) & node.size;
        acc = acc == null ? r : acc!.expandToInclude(r);
      }
      node.visitChildren(visit);
    }

    visitChildren(visit);
    return acc;
  }

  void _measure() {
    if (!attached || !hasSize) return;
    final area = _controller.companionAreaKey.currentContext?.findRenderObject();
    if (area is! RenderBox || !area.attached || !area.hasSize) return;
    if (_controller.current.id != _stepId) return;
    final origin = area.localToGlobal(Offset.zero);
    final global = tightBoundsGlobal() ?? (localToGlobal(Offset.zero) & size);
    final local = global.shift(-origin);
    final notifier = _controller.companion.contentBounds;
    final previous = notifier.value;
    if (previous == null || !_same(previous, local)) {
      notifier.value = local;
    }
  }

  static bool _same(Rect a, Rect b) =>
      (a.left - b.left).abs() < 0.5 &&
      (a.top - b.top).abs() < 0.5 &&
      (a.right - b.right).abs() < 0.5 &&
      (a.bottom - b.bottom).abs() < 0.5;
}
