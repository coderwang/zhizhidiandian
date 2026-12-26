import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhizhidiandian/core/utils/media_storage_service.dart';
import 'package:zhizhidiandian/core/utils/price_input_formatter.dart';
import 'package:zhizhidiandian/core/widgets/gentle_media_widgets.dart';
import 'package:zhizhidiandian/core/widgets/gentle_overlays.dart';
import 'package:zhizhidiandian/core/widgets/gentle_toast.dart';
import 'package:zhizhidiandian/core/widgets/gentle_widgets.dart';
import 'package:zhizhidiandian/data/models/review_model.dart';
import 'package:zhizhidiandian/providers/app_providers.dart';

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

    test('ReviewVerdict contains 9 rich attitudes and falls back safely on unknown key', () {
      expect(ReviewVerdict.values.length, 9);
      expect(ReviewVerdict.fromKey('amazing'), ReviewVerdict.amazing);
      expect(ReviewVerdict.fromKey('must_buy_again'), ReviewVerdict.mustBuyAgain);
      expect(ReviewVerdict.fromKey('good_value'), ReviewVerdict.goodValue);
      expect(ReviewVerdict.fromKey('occasional'), ReviewVerdict.occasional);
      expect(ReviewVerdict.fromKey('casual_visit'), ReviewVerdict.casualVisit);
      expect(ReviewVerdict.casualVisit.label, '闲时可逛');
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

    testWidgets('showMediaSourceSheet presents photo, video, and camera options',
        (tester) async {
      MediaPickAction? chosen;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    chosen = await showMediaSourceSheet(ctx, remainingSlots: 7);
                  },
                  child: const Text('打开选择框'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('打开选择框'));
      await tester.pumpAndSettle();

      expect(find.text('选择照片'), findsOneWidget);
      expect(find.text('选择视频'), findsOneWidget);
      expect(find.text('拍照'), findsOneWidget);
      expect(find.textContaining('还可添加 7 个'), findsOneWidget);

      await tester.tap(find.text('选择视频'));
      await tester.pumpAndSettle();
      expect(chosen, MediaPickAction.video);
    });

    testWidgets(
        'ReorderableMediaStrip renders video play badge, opens preview on tap, and enforces 9-item max',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('zzdd_strip_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final items = <String>[
        'review_images/v1.mp4',
        'review_images/p1.jpg',
      ];
      int? previewedIdx;
      var addTapped = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mediaStorageProvider.overrideWithValue(
              MediaStorageService(rootDirOverride: tempDir),
            ),
          ],
          child: MaterialApp(
            home: StatefulBuilder(
              builder: (ctx, setState) => Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ReorderableMediaStrip(
                    mediaPaths: items,
                    loading: false,
                    onAddTap: () => addTapped = true,
                    onPreviewTap: (i) => previewedIdx = i,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        final moved = items.removeAt(oldIndex);
                        items.insert(newIndex, moved);
                      });
                    },
                    onRemove: (i) => setState(() => items.removeAt(i)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 首位视频显示封面角标和播放角标，点击缩略图触发预览
      expect(find.text('封面'), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(find.text('照片/视频'), findsOneWidget);
      expect(find.text('2/9'), findsOneWidget);

      await tester.tap(find.byType(LocalReviewImage).first);
      await tester.pumpAndSettle();
      expect(previewedIdx, 0);

      await tester.tap(find.text('照片/视频'));
      await tester.pumpAndSettle();
      expect(addTapped, isTrue);

      // 达到 9 个上限时自动隐藏添加按钮
      final fullItems = List.generate(9, (i) => 'review_images/p$i.jpg');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mediaStorageProvider.overrideWithValue(
              MediaStorageService(rootDirOverride: tempDir),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: ReorderableMediaStrip(
                mediaPaths: fullItems,
                loading: false,
                onAddTap: () {},
                onPreviewTap: (_) {},
                onReorder: (_, _) {},
                onRemove: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('照片/视频'), findsNothing);

      // 验证大图轮播强约束下，视频播放圆圈不会被 Stack 拉伸撑满容器
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mediaStorageProvider.overrideWithValue(
              MediaStorageService(rootDirOverride: tempDir),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 358,
                  height: 250,
                  child: LocalReviewImage(
                    relativePath: 'review_images/banner.mp4',
                    width: double.infinity,
                    height: 250,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final playCircle = find.ancestor(
        of: find.byIcon(Icons.play_arrow_rounded),
        matching: find.byType(Container),
      );
      expect(tester.getSize(playCircle.first), const Size(36, 36));
    });
  });
}
