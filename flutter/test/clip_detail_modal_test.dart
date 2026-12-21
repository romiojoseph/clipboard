import 'package:clipboard/controllers/clipboard_controller.dart';
import 'package:clipboard/models/clip_model.dart';
import 'package:clipboard/theme/app_theme.dart';
import 'package:clipboard/widgets/center_feed/clip_detail_modal.dart';
import 'package:clipboard/widgets/common/code_highlight_view.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ClipModel buildClip(String content) => ClipModel(
    id: 1,
    content: content,
    pinned: false,
    saved: false,
    tags: '',
    createdAt: DateTime.utc(2026, 12, 20, 12),
  );

  Future<ClipboardController> pumpModal(
    WidgetTester tester,
    ClipModel clip,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = ClipboardController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: ClipDetailModal(clip: clip, controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  Finder scrollableWithAxis(AxisDirection axis) => find.byWidgetPredicate(
    (widget) => widget is Scrollable && widget.axisDirection == axis,
  );

  testWidgets(
    'long markdown response opens wrapped in plain text and scrolls',
    (tester) async {
      final content = [
        '## Summary',
        '',
        'Here is how the **importer** behaves when you run it.',
        '',
        ...List.generate(
          60,
          (i) =>
              '- Item $i: the line `print("hello")` is only an example and '
              'should wrap instead of being classified as Python.',
        ),
      ].join('\n');
      final clip = buildClip(content);
      expect(clip.detectedLanguage, 'markdown');
      expect(clip.isCode, isFalse);

      await pumpModal(tester, clip);

      // Prose defaults to the wrapped text view rather than code view.
      expect(find.byType(CodeHighlightView), findsNothing);

      final vertical = scrollableWithAxis(AxisDirection.down);
      expect(vertical, findsOneWidget);
      final state = tester.state<ScrollableState>(vertical);
      expect(state.position.maxScrollExtent, greaterThan(0));

      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(vertical)),
      );
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 240)));
      await tester.pumpAndSettle();
      expect(state.position.pixels, greaterThan(0));
    },
  );

  testWidgets('code view has working vertical and horizontal scroll', (
    tester,
  ) async {
    final content = [
      'def very_long_function_name(argument_one, argument_two):',
      ...List.generate(
        80,
        (i) =>
            '    value_$i = "${'x' * 120}"  # line $i with a very long value',
      ),
      '    return value_0',
    ].join('\n');
    final clip = buildClip(content);
    expect(clip.detectedLanguage, 'python');
    expect(clip.isCode, isTrue);

    await pumpModal(tester, clip);

    expect(find.byType(CodeHighlightView), findsOneWidget);
    expect(find.byType(Scrollbar), findsNWidgets(2));

    final vertical = scrollableWithAxis(AxisDirection.down);
    final horizontal = scrollableWithAxis(AxisDirection.right);
    final verticalState = tester.state<ScrollableState>(vertical);
    final horizontalState = tester.state<ScrollableState>(horizontal);
    expect(verticalState.position.maxScrollExtent, greaterThan(0));
    expect(horizontalState.position.maxScrollExtent, greaterThan(0));

    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      pointer.hover(tester.getCenter(find.byType(CodeHighlightView))),
    );
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 300)));
    await tester.pumpAndSettle();
    expect(verticalState.position.pixels, greaterThan(0));

    await tester.dragFrom(
      tester.getCenter(find.byType(CodeHighlightView)),
      const Offset(-200, 0),
    );
    await tester.pumpAndSettle();
    expect(horizontalState.position.pixels, greaterThan(0));
  });
}
