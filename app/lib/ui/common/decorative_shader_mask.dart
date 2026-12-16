import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// A decorative fade that can drop its layer without remounting the scrollable.
class DecorativeShaderMask extends StatelessWidget {
  const DecorativeShaderMask({
    super.key,
    required this.shaderCallback,
    this.blendMode = BlendMode.modulate,
    required this.child,
  });

  final ShaderCallback shaderCallback;
  final BlendMode blendMode;
  final Widget child;

  @override
  Widget build(BuildContext context) => _DecorativeShaderMask(
    enabled: !AppMotion.flatRendering(context),
    shaderCallback: shaderCallback,
    blendMode: blendMode,
    child: child,
  );
}

class _DecorativeShaderMask extends SingleChildRenderObjectWidget {
  const _DecorativeShaderMask({
    required this.enabled,
    required this.shaderCallback,
    required this.blendMode,
    required super.child,
  });

  final bool enabled;
  final ShaderCallback shaderCallback;
  final BlendMode blendMode;

  @override
  _RenderDecorativeShaderMask createRenderObject(BuildContext context) =>
      _RenderDecorativeShaderMask(enabled, shaderCallback: shaderCallback, blendMode: blendMode);

  @override
  void updateRenderObject(BuildContext context, _RenderDecorativeShaderMask renderObject) {
    renderObject
      ..shaderCallback = shaderCallback
      ..blendMode = blendMode
      ..enabled = enabled;
  }
}

class _RenderDecorativeShaderMask extends RenderShaderMask {
  _RenderDecorativeShaderMask(this._enabled, {required super.shaderCallback, required super.blendMode});

  bool _enabled;
  bool get enabled => _enabled;
  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    if (!value) layer = null;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => enabled && super.alwaysNeedsCompositing;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_enabled) {
      super.paint(context, offset);
    } else if (child != null) {
      context.paintChild(child!, offset);
    }
  }
}
