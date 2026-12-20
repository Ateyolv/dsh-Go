import 'package:dsh_app/ui/common/decorative_shader_mask.dart';
import 'package:dsh_app/ui/theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('flat rendering skips the shader and releases the mask layer', (tester) async {
    var calls = 0;
    final mask = DecorativeShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) {
        calls++;
        return _shader(rect);
      },
      child: const ColoredBox(color: Colors.blue),
    );
    Future<void> pump(bool flat) => tester.pumpWidget(AppMotionScope(fluid: false, flatRendering: flat, child: mask));

    await pump(true);
    final render = tester.renderObject<RenderShaderMask>(find.byType(DecorativeShaderMask));
    expect(render.needsCompositing, isFalse);
    expect(tester.layers.whereType<ShaderMaskLayer>(), isEmpty);
    expect(calls, 0);

    await pump(false);
    expect(render.needsCompositing, isTrue);
    expect(tester.layers.whereType<ShaderMaskLayer>().single.blendMode, BlendMode.dstIn);
    expect(calls, 1);

    await pump(true);
    expect(render.needsCompositing, isFalse);
    expect(render.debugLayer, isNull);
    expect(tester.layers.whereType<ShaderMaskLayer>(), isEmpty);
    expect(calls, 1);
  });

  testWidgets('changing only the scope preserves the scrollable and its position in both directions', (tester) async {
    final controller = ScrollController(keepScrollOffset: false);
    addTearDown(controller.dispose);
    final mask = DecorativeShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: _shader,
      child: SizedBox(
        width: 240,
        height: 160,
        child: ListView.builder(
          controller: controller,
          reverse: true,
          itemCount: 100,
          itemExtent: 48,
          itemBuilder: (_, i) => Text('line $i'),
        ),
      ),
    );
    Future<void> pump(bool flat) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: AppMotionScope(fluid: false, flatRendering: flat, child: mask),
      ),
    );

    await pump(false);
    controller.jumpTo(120);
    await tester.pump();
    final render = tester.renderObject<RenderShaderMask>(find.byType(DecorativeShaderMask));
    final state = tester.state<ScrollableState>(find.byType(Scrollable));
    final position = controller.position;
    expect(tester.layers.whereType<ShaderMaskLayer>(), hasLength(1));

    await pump(true);
    expect(tester.layers.whereType<ShaderMaskLayer>(), isEmpty);
    expect(tester.state<ScrollableState>(find.byType(Scrollable)), same(state));
    expect(controller.position, same(position));
    expect(controller.offset, 120);
    controller.jumpTo(260);
    await tester.pump();
    expect(tester.layers.whereType<ShaderMaskLayer>(), isEmpty);

    await pump(false);
    expect(tester.layers.whereType<ShaderMaskLayer>(), hasLength(1));
    expect(tester.renderObject<RenderShaderMask>(find.byType(DecorativeShaderMask)), same(render));
    expect(tester.state<ScrollableState>(find.byType(Scrollable)), same(state));
    expect(controller.position, same(position));
    expect(controller.offset, 260);
  });
}

Shader _shader(Rect rect) => const LinearGradient(colors: [Colors.transparent, Colors.white]).createShader(rect);
