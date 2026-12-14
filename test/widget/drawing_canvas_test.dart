import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:noor/app/constants.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/gold_button.dart';
import 'package:noor/features/drawing/domain/stroke_model.dart';
import 'package:noor/features/drawing/presentation/canvas_painter.dart';
import 'package:noor/features/drawing/presentation/drawing_canvas_screen.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapWithTheme(Widget child) {
  return MaterialApp(
    theme: JaanTheme.build(JaanThemeId.christmasPremium),
    home: child,
  );
}

void main() {
  testWidgets(
    'DrawingCanvasScreen exposes 8 colors, 3 sizes, eraser, undo/redo, clear',
    (WidgetTester tester) async {
      // Test at narrow phone width (375px) to verify responsive layout.
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrapWithTheme(const DrawingCanvasScreen()));
      await tester.pumpAndSettle();

      // Verify 8 color controls exist.
      for (var i = 1; i <= 8; i++) {
        expect(find.bySemanticsLabel('Color $i'), findsOneWidget);
      }

      // Verify 3 brush sizes exist.
      expect(find.byTooltip('Fine brush'), findsOneWidget);
      expect(find.byTooltip('Medium brush'), findsOneWidget);
      expect(find.byTooltip('Bold brush'), findsOneWidget);

      // Verify tool actions exist.
      expect(find.byTooltip('Eraser'), findsOneWidget);
      expect(find.byTooltip('Undo'), findsOneWidget);
      expect(find.byTooltip('Redo'), findsOneWidget);
      expect(find.byTooltip('Clear canvas'), findsOneWidget);

      // Draw a smooth stroke on the canvas surface.
      final surface = find.byKey(const ValueKey('jaan_drawing_surface'));
      expect(surface, findsOneWidget);

      await tester.drag(surface, const Offset(80, 60));
      await tester.pumpAndSettle();

      // Switch brush size & color, toggle eraser, and draw another stroke.
      await tester.tap(find.byTooltip('Bold brush'));
      await tester.tap(find.bySemanticsLabel('Color 2'));
      await tester.pump();
      await tester.drag(surface, const Offset(-60, 40));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Eraser'));
      await tester.pump();
      await tester.drag(surface, const Offset(30, -30));
      await tester.pumpAndSettle();

      // Undo removes the eraser stroke, Redo restores it.
      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Redo'));
      await tester.pumpAndSettle();

      // Verify stamps and dot-grid actions exist.
      expect(find.byTooltip('Heart stamp'), findsOneWidget);
      expect(find.byTooltip('Sparkle stamp'), findsOneWidget);

      // Clear removes all strokes cleanly and prompts inline if empty on send.
      await tester.tap(find.byTooltip('Clear canvas'));
      await tester.pumpAndSettle();

      final sendButton = find.widgetWithText(GoldButton, 'Send to her widget');
      expect(sendButton, findsOneWidget);
      await tester.tap(sendButton);
      await tester.pump();
      expect(
        find.text('Draw or stamp something on the pad first.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('JaanDrawingPainter.exportPng generates a 1080x1080 PNG', (
    WidgetTester tester,
  ) async {
    final palette = JaanPalette.forTheme(JaanThemeId.christmasPremium);
    final strokes = [
      DrawingStroke(
        points: const [Offset(0.2, 0.2), Offset(0.5, 0.7), Offset(0.8, 0.3)],
        color: palette.accentStart,
        normalizedWidth: BrushSize.bold.normalizedWidth,
      ),
      DrawingStroke(
        points: const [Offset(0.45, 0.45), Offset(0.55, 0.55)],
        color: Colors.transparent,
        normalizedWidth: BrushSize.medium.normalizedWidth,
        isEraser: true,
      ),
    ];

    final bytes = await tester.runAsync(
      () => JaanDrawingPainter.exportPng(
        strokes: strokes,
        backgroundColor: palette.canvasBackdrop,
      ),
    );

    expect(bytes, isNotNull);
    final decoded = img.decodePng(bytes!);
    expect(decoded, isNotNull);
    expect(decoded!.width, NoorConstants.drawingExportSize);
    expect(decoded.height, NoorConstants.drawingExportSize);
  });
}
