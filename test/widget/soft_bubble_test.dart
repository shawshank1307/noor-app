import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/core/widgets/soft_bubble.dart';

void main() {
  group('Soft bubble corner grouping tokens', () {
    test('assigns solo, first, middle, last positions for consecutive senders',
        () {
      expect(
        BubbleGroupHelper.positionAt(
          prevSenderUid: null,
          currentSenderUid: 'a',
          nextSenderUid: 'b',
        ),
        BubblePosition.solo,
      );
      expect(
        BubbleGroupHelper.positionAt(
          prevSenderUid: 'b',
          currentSenderUid: 'a',
          nextSenderUid: 'a',
        ),
        BubblePosition.first,
      );
      expect(
        BubbleGroupHelper.positionAt(
          prevSenderUid: 'a',
          currentSenderUid: 'a',
          nextSenderUid: 'a',
        ),
        BubblePosition.middle,
      );
      expect(
        BubbleGroupHelper.positionAt(
          prevSenderUid: 'a',
          currentSenderUid: 'a',
          nextSenderUid: 'b',
        ),
        BubblePosition.last,
      );
    });

    test('uses 23px outer corners and 6px touching corners with no tails', () {
      const outer = Radius.circular(23);
      const inner = Radius.circular(6);

      final sentFirst = BubbleStyleTokens.borderRadiusFor(
        isMine: true,
        position: BubblePosition.first,
      );
      expect(sentFirst.topLeft, outer);
      expect(sentFirst.topRight, outer);
      expect(sentFirst.bottomLeft, outer);
      expect(sentFirst.bottomRight, inner);

      final sentLast = BubbleStyleTokens.borderRadiusFor(
        isMine: true,
        position: BubblePosition.last,
      );
      expect(sentLast.topRight, inner);
      expect(sentLast.bottomRight, outer);

      final recvMiddle = BubbleStyleTokens.borderRadiusFor(
        isMine: false,
        position: BubblePosition.middle,
      );
      expect(recvMiddle.topLeft, inner);
      expect(recvMiddle.bottomLeft, inner);
      expect(recvMiddle.topRight, outer);
      expect(recvMiddle.bottomRight, outer);
    });
  });

  group('SoftTextBubble & SoftMediaBubble rendering', () {
    testWidgets('constrains bubble width <= 75% and renders borderless media',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: JaanTheme.build(JaanThemeId.christmasPremium),
          home: Scaffold(
            body: Column(
              children: [
                SoftTextBubble(
                  text:
                      'This is a long romantic message that must wrap cleanly under seventy-five percent of the screen width without ever overflowing.',
                  timestampLabel: '2m ago',
                  isMine: true,
                  position: BubblePosition.first,
                  animateAppear: false,
                ),
                SoftMediaBubble(
                  media: const ColoredBox(color: Colors.amber),
                  timestampLabel: '1m ago',
                  isMine: false,
                  position: BubblePosition.solo,
                  animateAppear: false,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bubbleBox = tester.getSize(find.byType(DecoratedBox).first);
      expect(bubbleBox.width, lessThanOrEqualTo(400 * 0.75 + 0.1));
      expect(find.text('2m ago'), findsOneWidget);
      expect(find.text('1m ago'), findsOneWidget);
    });
  });
}
