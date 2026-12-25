import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';
import 'package:zhizhidiandian/app.dart';
import 'package:zhizhidiandian/core/database/app_database.dart';
import 'package:zhizhidiandian/core/utils/media_storage_service.dart';
import 'package:zhizhidiandian/core/widgets/gentle_toast.dart';
import 'package:zhizhidiandian/providers/app_providers.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late SharedPreferences prefs;
  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    tempDir = await Directory.systemTemp.createTemp('zzdd_widget_test_');
    db = await AppDatabase.openAtPath(
      inMemoryDatabasePath,
      factory: databaseFactoryFfiNoIsolate,
    );
  });

  tearDown(() async {
    GentleToast.clearAll();
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets(
      'Full user flow: home -> create review -> detail -> discover -> settings',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          mediaStorageProvider.overrideWithValue(
            MediaStorageService(rootDirOverride: tempDir),
          ),
        ],
        child: const ZhizhidiandianApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. 首页展示标题与默认分类
    expect(find.text('指指点点'), findsOneWidget);
    expect(find.text('美食探店'), findsOneWidget);
    expect(find.text('还没有记下第一笔点评'), findsOneWidget);

    // 2. 点击「记一笔」进入点评编辑器
    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    expect(find.text('写一条新点评'), findsOneWidget);

    // 填写商品名与店铺名
    await tester.enterText(
      find.widgetWithText(TextField, '具体商品 / 体验项目 *'),
      '开心果巴斯克蛋糕',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '店铺 / 品牌名称'),
      '微风甜品屋',
    );

    // 填写价格（尝试输入 7 位价格验证展示）
    final priceField = find.widgetWithText(TextField, '商品价格');
    final verticalScrollable = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    await tester.scrollUntilVisible(
      priceField,
      200,
      scrollable: verticalScrollable.last,
    );
    await tester.enterText(priceField, '1234567');
    await tester.pump();

    // 点选快捷夸夸标签，同时在夸夸输入框里留一条未点「添加」的文字验证自动吸收
    final quickPraise = find.text('+ 口感惊艳');
    await tester.scrollUntilVisible(
      quickPraise,
      240,
      scrollable: verticalScrollable.last,
    );
    await tester.ensureVisible(quickPraise);
    await tester.pumpAndSettle();
    await tester.tap(quickPraise);
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextField, '写一条赞美，回车或点添加...'),
      '开心果酱超浓郁',
    );
    await tester.pump();

    // 保存点评
    await tester.tap(find.text('完成并保存'));
    await tester.pumpAndSettle();

    // 3. 回到首页并验证快捷红黑榜胶囊与卡片
    expect(find.text('红榜推荐'), findsOneWidget);
    expect(find.text('拔草避雷'), findsOneWidget);
    expect(find.text('开心果巴斯克蛋糕'), findsOneWidget);
    expect(find.text('微风甜品屋'), findsOneWidget);
    expect(find.text('¥12345...'), findsOneWidget);

    // 4. 点击进入点评详情页（验证 7 位价格与自动吸收的赞美条目）
    await tester.tap(find.text('开心果巴斯克蛋糕'));
    await tester.pumpAndSettle();
    expect(find.text('¥1234567'), findsOneWidget);
    expect(find.text('夸夸亮点'), findsOneWidget);
    expect(find.text('口感惊艳'), findsOneWidget);
    expect(find.text('开心果酱超浓郁'), findsOneWidget);
    expect(find.byTooltip('复制点评文案'), findsOneWidget);

    // 返回首页并切换到底部「发现」与「全部店铺」
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('发现'));
    await tester.pumpAndSettle();
    expect(find.text('帮我选 · 纠结终结器'), findsOneWidget);
    final topShopsFinder = find.text('常去店铺排行榜');
    await tester.scrollUntilVisible(
      topShopsFinder,
      200,
      scrollable: verticalScrollable.first,
    );
    expect(topShopsFinder, findsOneWidget);

    // 进入「我的店铺名录」
    await tester.tap(find.text('全部店铺 >'));
    await tester.pumpAndSettle();
    expect(find.text('我的店铺名录'), findsOneWidget);
    expect(find.text('微风甜品屋'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('数据备份与换机迁移'), findsOneWidget);
    expect(find.text('导出备份'), findsOneWidget);
    expect(find.text('导入还原'), findsOneWidget);
    expect(find.text('隐私应用锁'), findsOneWidget);
  });
}
