import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhizhidiandian/core/utils/price_input_formatter.dart';
import 'package:zhizhidiandian/core/widgets/gentle_overlays.dart';
import 'package:zhizhidiandian/core/widgets/gentle_toast.dart';
import 'package:zhizhidiandian/core/widgets/gentle_widgets.dart';
import 'package:zhizhidiandian/data/models/review_model.dart';

void main() {
  tearDown(GentleToast.clearAll);

  group('PriceInputFormatter', () {
    const formatter = PriceInputFormatter();

    TextEditingValue apply(String oldText, String newText) {
      return formatter.formatEditUpdate(
        TextEditingValue(text: oldText),
        TextEditingValue(text: newText),
      );
    }

    test('allows up to 7 digits and 2 decimals without clearing on invalid edits', () {
      expect(apply('', '1234567').text, '1234567');
      expect(apply('1234567', '12345678').text, '1234567'); // 拒收第 8 位，绝不清空
      expect(apply('', '12345.67').text, '12345.67'); // 7 个数字 + 2 位小数
      expect(apply('12345.67', '12345.678').text, '12345.67'); // 拒收第 3 位小数
      expect(apply('123456.7', '123456.78').text, '123456.7'); // 超 7 个数字拒收
      expect(apply('12.5', '12.5.').text, '12.5'); // 拒收多余小数点
      expect(apply('12.5', '12.5a').text, '12.5'); // 拒收非数字字符
      expect(apply('12', '-12').text, '12'); // 拒收负号
      expect(apply('', '.5').text, ''); // 拒收小数点开头
      expect(apply('0', '00').text, '0'); // 拒收前导双零
      expect(apply('0', '0.').text, '0.');
      expect(apply('0.', '0.50').text, '0.50');
      expect(apply('18', '').text, ''); // 允许正常清空退格
    });
  });

  group('GentleToast 3-layer stack', () {
    testWidgets('stacks at most 3 toasts immediately and evicts oldest on 4th',
        (tester) async {
      late BuildContext rootCtx;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) =>
              GentleToastHost(child: child ?? const SizedBox.shrink()),
          home: Builder(
            builder: (ctx) {
              rootCtx = ctx;
              return const Scaffold(body: Center(child: Text('Host')));
            },
          ),
        ),
      );

      GentleToast.show(rootCtx, '第一条提示');
      GentleToast.show(rootCtx, '第二条提示');
      GentleToast.show(rootCtx, '第三条提示');
      await tester.pump();

      expect(find.text('第一条提示'), findsOneWidget);
      expect(find.text('第二条提示'), findsOneWidget);
      expect(find.text('第三条提示'), findsOneWidget);

      // 触发第 4 条时，最早的第一条立即消失，保持最多 3 层
      GentleToast.show(rootCtx, '第四条提示');
      await tester.pump();

      expect(find.text('第一条提示'), findsNothing);
      expect(find.text('第二条提示'), findsOneWidget);
      expect(find.text('第三条提示'), findsOneWidget);
      expect(find.text('第四条提示'), findsOneWidget);

      // 超时后全部自动消失
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('第四条提示'), findsNothing);
    });
  });

  group('Gentle overlays & expanded verdicts', () {
    testWidgets('GentleSelectField opens soft sheet and updates selection',
        (tester) async {
      String selected = 'a';
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (ctx, setState) {
              return Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(20),
                  child: GentleSelectField<String>(
                    label: '测试选项',
                    value: selected,
                    options: const [
                      GentleSelectOption(value: 'a', label: '选项甲'),
                      GentleSelectOption(value: 'b', label: '选项乙'),
                    ],
                    onChanged: (v) => setState(() => selected = v),
                  ),
                ),
              );
            },
          ),
        ),
      );

      expect(find.text('选项甲'), findsOneWidget);
      await tester.tap(find.text('选项甲'));
      await tester.pumpAndSettle();

      expect(find.text('选择测试选项'), findsOneWidget);
      await tester.tap(find.text('选项乙'));
      await tester.pumpAndSettle();
      expect(find.text('选项乙'), findsOneWidget);
    });

    test('ReviewVerdict contains 8 rich attitudes and falls back safely on unknown key', () {
      expect(ReviewVerdict.values.length, 8);
      expect(ReviewVerdict.fromKey('amazing'), ReviewVerdict.amazing);
      expect(ReviewVerdict.fromKey('must_buy_again'), ReviewVerdict.mustBuyAgain);
      expect(ReviewVerdict.fromKey('good_value'), ReviewVerdict.goodValue);
      expect(ReviewVerdict.fromKey('occasional'), ReviewVerdict.occasional);
      expect(ReviewVerdict.fromKey('overpriced'), ReviewVerdict.overpriced);
      expect(ReviewVerdict.fromKey('avoid'), ReviewVerdict.avoid);
      expect(ReviewVerdict.fromKey('unknown_key'), ReviewVerdict.worthTrying);
    });

    testWidgets('HalfStarRatingPicker supports 0.0 via button, re-tapping 0.5, and dragging left',
        (tester) async {
      double rating = 4.0;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (ctx, setState) {
              return Scaffold(
                body: Center(
                  child: HalfStarRatingPicker(
                    rating: rating,
                    onChanged: (v) => setState(() => rating = v),
                  ),
                ),
              );
            },
          ),
        ),
      );

      expect(find.text('4.0 分'), findsOneWidget);
      expect(find.text('0分'), findsOneWidget);

      // 一键置 0 分
      await tester.tap(find.text('0分'));
      await tester.pumpAndSettle();
      expect(rating, 0.0);
      expect(find.text('0.0 分'), findsOneWidget);
      expect(find.text('0分'), findsNothing);

      // 点击第一颗星左半边变为 0.5 分，再点一次切回 0.0 分
      final starsBox = find.byType(GestureDetector).first;
      await tester.tapAt(tester.getTopLeft(starsBox) + const Offset(10, 15));
      await tester.pumpAndSettle();
      expect(rating, 0.5);

      await tester.tapAt(tester.getTopLeft(starsBox) + const Offset(10, 15));
      await tester.pumpAndSettle();
      expect(rating, 0.0);

      // 点击高分后再向左拖到最左侧边缘回到 0.0 分
      await tester.tapAt(tester.getTopLeft(starsBox) + const Offset(120, 15));
      await tester.pumpAndSettle();
      expect(rating, greaterThan(0.5));

      await tester.dragFrom(
        tester.getTopLeft(starsBox) + const Offset(120, 15),
        const Offset(-130, 0),
      );
      await tester.pumpAndSettle();
      expect(rating, 0.0);
    });
  });
}
