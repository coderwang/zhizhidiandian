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
import 'package:zhizhidiandian/data/repositories/review_repository.dart';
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

    // 3. 回到首页并验证快捷态度栏已移除且点评卡片正常展示
    expect(find.text('全部态度'), findsNothing);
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
    expect(find.byTooltip('复制点评文案'), findsNothing);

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

  testWidgets(
      'Drafts redesign flow: permanent button, empty state, search-only, direct edit, and linked-review dialogs',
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

    // 1. 筛选面板中已移除「只看草稿箱」
    await tester.tap(find.byTooltip('筛选与排序'));
    await tester.pumpAndSettle();
    expect(find.text('只看草稿箱'), findsNothing);
    await tester.tap(find.text('应用筛选'));
    await tester.pumpAndSettle();

    // 2. 无草稿时顶部草稿箱按钮依然常驻，点进去显示空态且无任何筛选项或分类
    expect(find.text('草稿箱'), findsOneWidget);
    await tester.tap(find.text('草稿箱'));
    await tester.pumpAndSettle();
    expect(find.text('草稿箱还是空的'), findsOneWidget);
    expect(find.text('美食探店'), findsNothing);
    expect(find.byTooltip('筛选与排序'), findsNothing);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    // 3. 创建一条正式发布的点评
    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, '具体商品 / 体验项目 *'),
      '生椰拿铁',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '店铺 / 品牌名称'),
      '白日梦咖啡',
    );
    await tester.tap(find.text('完成并保存'));
    await tester.pumpAndSettle();
    expect(find.text('生椰拿铁'), findsOneWidget);

    // 4. 进入点评详情 -> 点编辑 -> 修改并「存草稿」-> 原点评不消失且关联草稿生成
    await tester.tap(find.text('生椰拿铁'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, '具体商品 / 体验项目 *'),
      '生椰拿铁（少冰版）',
    );
    await tester.tap(find.text('存草稿').first);
    await tester.pumpAndSettle();

    // 原详情页仍展示原点评「生椰拿铁」
    expect(find.text('生椰拿铁'), findsOneWidget);

    // 5. 再次点击详情页编辑按钮 -> 弹窗让用户选择「继续编辑」或「放弃原有编辑，重新编辑」
    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();
    expect(find.text('发现未发布的编辑草稿'), findsOneWidget);
    expect(find.text('继续编辑'), findsOneWidget);
    expect(find.text('放弃原有编辑，重新编辑'), findsOneWidget);

    // 选择「继续编辑」进入草稿编辑页，直接返回后去草稿箱验证直达编辑页
    await tester.tap(find.text('继续编辑'));
    await tester.pumpAndSettle();
    expect(find.text('编辑草稿'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    // 6. 首页顶部显示「草稿 1」，进入草稿箱，点击草稿直接进入编辑页（无预览页）
    expect(find.text('草稿 1'), findsOneWidget);
    await tester.tap(find.text('草稿 1'));
    await tester.pumpAndSettle();
    expect(find.text('生椰拿铁（少冰版）'), findsOneWidget);
    expect(find.text('关联原点评'), findsOneWidget);

    await tester.tap(find.text('生椰拿铁（少冰版）'));
    await tester.pumpAndSettle();
    expect(find.text('编辑草稿'), findsOneWidget);

    // 7. 点击「发布点评」-> 弹窗选择「覆盖原点评」还是「作为新点评发布」
    await tester.tap(find.text('发布点评'));
    await tester.pumpAndSettle();
    expect(find.text('如何发布这条草稿？'), findsOneWidget);
    expect(find.text('覆盖原点评'), findsOneWidget);
    expect(find.text('作为新点评发布'), findsOneWidget);

    // 选择「覆盖原点评」-> 草稿清空，首页更新为新标题且仍为 1 条点评
    await tester.tap(find.text('覆盖原点评'));
    await tester.pumpAndSettle();
    expect(find.text('草稿箱还是空的'), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('草稿箱'), findsOneWidget);
    expect(find.text('生椰拿铁（少冰版）'), findsOneWidget);
    expect(find.text('生椰拿铁'), findsNothing);

    // 等待顶部提示 Toast 自动消失，避免测试结束时残留计时器
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
      'Wishlist tab flow: create place/item wishes, convert to review, view linked review, and delete completed wish',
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

    // 1. 底部导航存在「心愿单」Tab，切换到心愿单展示空态
    expect(find.text('心愿单'), findsOneWidget);
    await tester.tap(find.text('心愿单'));
    await tester.pumpAndSettle();
    expect(find.text('心愿单还是空的'), findsOneWidget);

    // 2. 点击「记心愿」创建一条「想去的地方」心愿
    await tester.tap(find.text('记心愿'));
    await tester.pumpAndSettle();
    expect(find.text('记一个小心愿'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, '想去哪里 / 想吃什么 *'),
      '山野茶社·桂花冷萃',
    );
    await tester.tap(find.text('超想去'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextField, '店铺 / 场馆名称'),
      '山野茶社',
    );
    await tester.tap(find.text('保存心愿'));
    await tester.pumpAndSettle();

    // 列表展示待实现心愿与优先级标签
    expect(find.text('山野茶社·桂花冷萃'), findsOneWidget);
    expect(find.text('超想去'), findsOneWidget);
    expect(find.text('待实现 (1)'), findsOneWidget);

    // 3. 点击「完成打卡」-> 选择「去写一条点评」-> 自动预填并发布
    await tester.tap(find.text('完成打卡'));
    await tester.pumpAndSettle();
    expect(find.text('完成这条心愿啦？'), findsOneWidget);
    await tester.tap(find.text('去写一条点评'));
    await tester.pumpAndSettle();

    expect(find.text('写一条新点评'), findsOneWidget);
    expect(find.text('山野茶社·桂花冷萃'), findsOneWidget);
    await tester.tap(find.text('完成并保存'));
    await tester.pumpAndSettle();

    // 4. 回到心愿单：待实现为 0，切到「已实现 (1)」可查看关联点评并支持删除心愿
    expect(find.text('待实现 (0)'), findsOneWidget);
    expect(find.text('已实现 (1)'), findsOneWidget);
    await tester.tap(find.text('已实现 (1)'));
    await tester.pumpAndSettle();

    expect(find.text('山野茶社·桂花冷萃'), findsOneWidget);
    expect(find.text('查看点评'), findsOneWidget);
    expect(find.text('清空已实现'), findsOneWidget);

    // 删除该已实现心愿，确认不会影响点评簿里已发布的点评
    await tester.tap(find.byTooltip('删除心愿'));
    await tester.pumpAndSettle();
    expect(find.text('删除这条心愿？'), findsOneWidget);
    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();
    expect(find.text('还没有已实现的心愿'), findsOneWidget);

    // 切回「点评簿」确认刚发布的点评完好保留
    await tester.tap(find.text('点评簿'));
    await tester.pumpAndSettle();
    expect(find.text('山野茶社·桂花冷萃'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
      'CategoriesScreen supports smooth drag reorder without flicker and blocks duplicate names',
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

    // 从首页进入「分类与维度管理」
    final manageChip = find.widgetWithText(ActionChip, '管理分类');
    await tester.scrollUntilVisible(
      manageChip,
      200,
      scrollable: find
          .ancestor(
            of: find.text('美食探店'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(manageChip);
    await tester.pumpAndSettle();
    expect(find.text('分类与维度管理'), findsOneWidget);

    // 尝试创建同名分类「美食探店」，应被拦截并保留在弹窗内
    await tester.tap(find.text('新建分类'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '分类名称'), '美食探店');
    await tester.tap(find.text('保存分类'));
    await tester.pumpAndSettle();
    expect(find.text('已存在同名分类「美食探店」，请换一个名称'), findsAtLeastNWidgets(1));
    await tester.tapAt(const Offset(20, 40)); // 点击遮罩关闭弹窗
    await tester.pumpAndSettle();

    // 验证拖拽前顺序：「美食探店」在「饮品甜点」上方
    final foodTopBefore = tester.getTopLeft(find.text('美食探店')).dy;
    final drinkTopBefore = tester.getTopLeft(find.text('饮品甜点')).dy;
    expect(foodTopBefore, lessThan(drinkTopBefore));

    // 按住第一项右侧拖拽手柄，平滑向下拖过第二项中心并松手
    final firstHandle = find.byIcon(Icons.drag_handle_rounded).first;
    final startPos = tester.getCenter(firstHandle);
    final dragDy = (drinkTopBefore - foodTopBefore) + 45;
    final gesture = await tester.startGesture(startPos);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(Offset(0, dragDy));
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.up();
    // 仅 pump 一帧验证乐观更新立刻生效（不会闪回旧位置）
    await tester.pump();
    final foodTopImmediate = tester.getTopLeft(find.text('美食探店')).dy;
    final drinkTopImmediate = tester.getTopLeft(find.text('饮品甜点')).dy;
    expect(drinkTopImmediate, lessThan(foodTopImmediate));

    await tester.pumpAndSettle();
    final foodTopAfter = tester.getTopLeft(find.text('美食探店')).dy;
    final drinkTopAfter = tester.getTopLeft(find.text('饮品甜点')).dy;
    expect(drinkTopAfter, lessThan(foodTopAfter));

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
      'BillScreen opens from Discover AppBar icon and shows monthly/yearly spending and insights',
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

    // 先创建一条带价格的点评
    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, '具体商品 / 体验项目 *'),
      '手作可露丽',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '店铺 / 品牌名称'),
      '南风甜品社',
    );
    final priceField = find.widgetWithText(TextField, '商品价格');
    final verticalScrollable = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    await tester.scrollUntilVisible(
      priceField,
      200,
      scrollable: verticalScrollable.last,
    );
    await tester.enterText(priceField, '38');
    await tester.pump();
    await tester.tap(find.text('完成并保存'));
    await tester.pumpAndSettle();

    // 切到「发现」并点击右上角账单图标
    await tester.tap(find.text('发现'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('消费账单'), findsOneWidget);
    await tester.tap(find.byTooltip('消费账单'));
    await tester.pumpAndSettle();

    // 验证月度账单总览、趋势图与价值洞察
    expect(find.text('消费账单'), findsOneWidget);
    expect(find.text('按月'), findsOneWidget);
    expect(find.text('按年'), findsOneWidget);
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('近 6 个月花费趋势'), findsOneWidget);
    expect(find.text('钱花得值不值'), findsOneWidget);
    expect(find.text('¥38'), findsAtLeastNWidgets(1));

    // 切换到「按年」
    await tester.tap(find.text('按年'));
    await tester.pumpAndSettle();
    expect(find.text('月均花费'), findsOneWidget);

    // 滚动到消费明细并点击跳转点评详情
    final detailItem = find.text('手作可露丽').last;
    await tester.scrollUntilVisible(
      detailItem,
      240,
      scrollable: verticalScrollable.last,
    );
    await tester.tap(detailItem);
    await tester.pumpAndSettle();
    expect(find.text('南风甜品社'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('ReviewEditorScreen supports 0.0 overall rating and 0.0 sub-dimension score between unrated and 0.5',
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

    // 打开写点评页
    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, '具体商品 / 体验项目 *'),
      '难吃拌面',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '店铺 / 品牌名称'),
      '踩雷小馆',
    );

    // 综合评分点「0分」按钮设为 0.0 分
    expect(find.text('0分'), findsOneWidget);
    await tester.tap(find.text('0分'));
    await tester.pumpAndSettle();
    expect(find.text('0.0 分'), findsOneWidget);
    expect(find.text('0分'), findsNothing);

    // 滚动到分项评分区域，验证滑块支持 未评(0) -> 0.0(1) -> 0.5(2) ... -> 5.0(11)
    final scrollable = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    await tester.scrollUntilVisible(
      find.text('「美食探店」分项评分'),
      300,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();

    final sliders = find.byType(Slider);
    expect(sliders, findsNWidgets(4));
    final firstSlider = tester.widget<Slider>(sliders.first);
    expect(firstSlider.min, 0);
    expect(firstSlider.max, 11);
    expect(firstSlider.divisions, 11);
    expect(firstSlider.value, 0); // 初始为未评

    // 模拟选到第 1 档（0.0 分）与第 2 档（0.5 分）
    firstSlider.onChanged!(1);
    await tester.pumpAndSettle();
    expect(find.text('0.0'), findsOneWidget);

    final secondSlider = tester.widget<Slider>(sliders.at(1));
    secondSlider.onChanged!(2);
    await tester.pumpAndSettle();
    expect(find.text('0.5'), findsOneWidget);

    // 保存并校验数据库与详情页
    await tester.tap(find.text('完成并保存'));
    await tester.pumpAndSettle();

    final repo = ReviewRepository(db);
    final saved = await repo.getReviews();
    expect(saved.length, 1);
    expect(saved.first.rating, 0.0);
    expect(saved.first.subScores, {'口味': 0.0, '环境': 0.5});

    // 进入详情页确认 0.0 分与分项 0.0 / 0.5 正常展示
    await tester.tap(find.text('难吃拌面'));
    await tester.pumpAndSettle();
    expect(find.text('分项维度评分'), findsOneWidget);
    expect(find.text('0.0'), findsAtLeastNWidgets(2));
    expect(find.text('0.5'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
  });
}
