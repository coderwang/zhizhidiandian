import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';
import 'package:zhizhidiandian/core/database/app_database.dart';
import 'package:zhizhidiandian/core/utils/backup_service.dart';
import 'package:zhizhidiandian/core/utils/formatters.dart';
import 'package:zhizhidiandian/core/utils/media_storage_service.dart';
import 'package:zhizhidiandian/data/models/review_model.dart';
import 'package:zhizhidiandian/data/models/wishlist_model.dart';
import 'package:zhizhidiandian/data/repositories/review_repository.dart';
import 'package:zhizhidiandian/features/discover/bill_analytics.dart';

void main() {
  sqfliteFfiInit();

  group('ReviewRepository & BackupService', () {
    late Database db;
    late ReviewRepository repo;
    late Directory tempDir;

    setUp(() async {
      db = await AppDatabase.openAtPath(
        inMemoryDatabasePath,
        factory: databaseFactoryFfi,
      );
      repo = ReviewRepository(db);
      tempDir = await Directory.systemTemp.createTemp('zzdd_test_');
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('seeds 8 default categories and supports CRUD + safe deletion migration',
        () async {
      final defaults = await repo.getCategories();
      expect(defaults.length, 8);
      expect(defaults.first.name, '美食探店');
      expect(defaults.any((c) => c.name == '咖啡茶饮'), isFalse);
      expect(defaults.any((c) => c.name == '品质外卖'), isTrue);
      expect(defaults.any((c) => c.name == '时尚穿搭'), isTrue);
      expect(defaults.any((c) => c.name == '大额消费'), isTrue);
      expect(defaults.any((c) => c.name == '旅游景点'), isTrue);

      final custom = await repo.saveCategory(
        name: '私藏烘焙',
        iconKey: 'bakery',
        colorValue: 0xFFE59B78,
        subDimensions: ['酥脆度', '黄油香气', '甜度'],
      );
      expect(custom.name, '私藏烘焙');
      expect(custom.subDimensions, ['酥脆度', '黄油香气', '甜度']);

      // 不允许创建同名分类（含首尾空格）
      await expectLater(
        () => repo.saveCategory(
          name: ' 私藏烘焙 ',
          iconKey: 'bakery',
          colorValue: 0xFFE59B78,
          subDimensions: const [],
        ),
        throwsStateError,
      );

      // 不允许把已有分类重命名为其他已存在分类名
      await expectLater(
        () => repo.saveCategory(
          id: custom.id,
          name: '美食探店',
          iconKey: 'bakery',
          colorValue: 0xFFE59B78,
          subDimensions: const ['酥脆度'],
        ),
        throwsStateError,
      );

      // 编辑当前分类保持原名称时正常允许
      final editedSameName = await repo.saveCategory(
        id: custom.id,
        name: '私藏烘焙',
        iconKey: 'bakery',
        colorValue: 0xFFE59B78,
        subDimensions: const ['酥脆度', '黄油香气', '甜度'],
      );
      expect(editedSameName.id, custom.id);

      final review = await repo.saveReview(
        categoryId: custom.id,
        shopName: '云朵面包房',
        shopArea: '静安寺',
        productName: '海盐碱水结',
        price: 16,
        rating: 4.5,
        verdict: ReviewVerdict.mustBuyAgain,
      );

      // 删除自定义分类并迁移点评到默认分类
      await repo.deleteCategory(
        custom.id,
        fallbackCategoryId: defaults.first.id,
      );

      final migrated = await repo.getReviewById(review.id);
      expect(migrated, isNotNull);
      expect(migrated!.categoryId, defaults.first.id);
    });

    test('prunes removed sub-dimensions from existing reviews and drafts on category update/delete',
        () async {
      final cats = await repo.getCategories();
      final foodCat = cats.firstWhere((c) => c.name == '美食探店');
      final fashionCat = cats.firstWhere((c) => c.name == '时尚穿搭');

      // 美食探店默认维度：['口味', '环境', '服务', '性价比']
      // 时尚穿搭默认维度：['版型剪裁', '面料舒适', '百搭度', '性价比']
      final publishedFood = await repo.saveReview(
        categoryId: foodCat.id,
        shopName: '小满面馆',
        productName: '招牌拌面',
        rating: 4.5,
        verdict: ReviewVerdict.mustBuyAgain,
        subScores: {'口味': 5.0, '环境': 4.0, '性价比': 4.5},
      );
      final draftFood = await repo.saveReview(
        categoryId: foodCat.id,
        shopName: '小满面馆',
        productName: '卤蛋',
        rating: 4.0,
        verdict: ReviewVerdict.worthTrying,
        subScores: {'环境': 3.5, '性价比': 4.0},
        isDraft: true,
      );
      final publishedFashion = await repo.saveReview(
        categoryId: fashionCat.id,
        shopName: '某买手店',
        productName: '羊毛开衫',
        rating: 4.5,
        verdict: ReviewVerdict.worthTrying,
        subScores: {'版型剪裁': 4.5, '性价比': 4.0},
      );

      // 删除美食探店的「环境」和「性价比」维度
      await repo.saveCategory(
        id: foodCat.id,
        name: foodCat.name,
        iconKey: foodCat.iconKey,
        colorValue: foodCat.colorValue,
        subDimensions: const ['口味', '服务'],
        sortOrder: foodCat.sortOrder,
      );

      final refreshedFood = await repo.getReviewById(publishedFood.id);
      expect(refreshedFood!.subScores, {'口味': 5.0});

      final refreshedDraft = await repo.getReviewById(draftFood.id);
      expect(refreshedDraft!.subScores, isEmpty);

      // 其他分类中同名维度「性价比」不受影响
      final refreshedFashion = await repo.getReviewById(publishedFashion.id);
      expect(refreshedFashion!.subScores, {'版型剪裁': 4.5, '性价比': 4.0});

      // 删除自定义分类并迁移到时尚穿搭时，仅保留目标分类支持的同名维度
      final customCat = await repo.saveCategory(
        name: '买手杂货',
        iconKey: 'shopping',
        colorValue: 0xFF7CA7D9,
        subDimensions: const ['设计感', '性价比'],
      );
      final customReview = await repo.saveReview(
        categoryId: customCat.id,
        shopName: '生活杂货铺',
        productName: '帆布托特包',
        rating: 4.5,
        verdict: ReviewVerdict.worthTrying,
        subScores: {'设计感': 5.0, '性价比': 4.0},
      );

      await repo.deleteCategory(
        customCat.id,
        fallbackCategoryId: fashionCat.id,
      );
      final migratedCustom = await repo.getReviewById(customReview.id);
      expect(migratedCustom!.categoryId, fashionCat.id);
      expect(migratedCustom.subScores, {'性价比': 4.0});
    });

    test('reuses same shop across reviews and filters across all dimensions',
        () async {
      final cats = await repo.getCategories();
      final cafeId = cats.firstWhere((c) => c.name == '饮品甜点').id;

      final r1 = await repo.saveReview(
        categoryId: cafeId,
        shopName: '清风咖啡馆',
        shopArea: '三里屯',
        shopAddress: '工体北路 8 号',
        productName: '桂花燕麦拿铁',
        price: 34,
        rating: 4.5,
        verdict: ReviewVerdict.mustBuyAgain,
        praises: ['桂花香很自然', '燕麦奶顺滑'],
        complaints: ['冰块略多'],
        subScores: {'香气': 5.0, '口感': 4.5},
        note: '少冰三分糖最佳',
      );

      final r2 = await repo.saveReview(
        categoryId: cafeId,
        shopName: '清风咖啡馆',
        productName: '抹茶巴斯克',
        price: 42,
        rating: 2.0,
        verdict: ReviewVerdict.avoid,
        complaints: ['偏甜腻'],
      );

      // 同一店铺复用
      expect(r1.shopId, r2.shopId);
      final shopReviews = await repo.getReviews(shopId: r1.shopId);
      expect(shopReviews.length, 2);

      // 草稿不出现在默认列表中
      await repo.saveReview(
        categoryId: cafeId,
        shopName: '清风咖啡馆',
        productName: '手冲耶加雪菲',
        rating: 4.0,
        verdict: ReviewVerdict.worthTrying,
        isDraft: true,
      );
      expect(await repo.getDraftCount(), 1);
      final published = await repo.getReviews();
      expect(published.length, 2);

      // 时间倒序与最新记录顺序相反
      final byLatest = await repo.getReviews(
        filter: const ReviewFilter(sortBy: ReviewSortBy.latest),
      );
      final byOldest = await repo.getReviews(
        filter: const ReviewFilter(sortBy: ReviewSortBy.oldest),
      );
      expect(byOldest.map((e) => e.id).toList(),
          byLatest.map((e) => e.id).toList().reversed.toList());

      // 关键词搜索赞美内容
      final searchPraise = await repo.getReviews(
        filter: const ReviewFilter(query: '桂花香'),
      );
      expect(searchPraise.length, 1);
      expect(searchPraise.first.id, r1.id);

      // 价格上限 + 最低分筛选
      final budgetFilter = await repo.getReviews(
        filter: const ReviewFilter(minRating: 4.0, maxPrice: 35, area: '三里屯'),
      );
      expect(budgetFilter.length, 1);
      expect(budgetFilter.first.productName, '桂花燕麦拿铁');

      // 追评时间线
      final fu = await repo.addFollowUp(
        reviewId: r1.id,
        content: '二刷依然很稳，换成热饮更香',
        rating: 5.0,
      );
      final updatedR1 = await repo.getReviewById(r1.id);
      expect(updatedR1!.followUps.length, 1);
      expect(updatedR1.followUps.first.id, fu.id);

      // 帮我选排除避雷项
      final picked = await repo.pickRandomReview(
        categoryId: cafeId,
        minRating: 1.0,
        excludeAvoid: true,
      );
      expect(picked, isNotNull);
      expect(picked!.id, r1.id);

      // 统计结果准确
      final stats = await repo.getStats();
      expect(stats.totalPublished, 2);
      expect(stats.draftCount, 1);
      expect(stats.totalSpent, 76);
      expect(stats.avoidCount, 1);
      expect(stats.topShops.first.shop.name, '清风咖啡馆');
    });

    test('exports and restores full ZIP backup including local images and cleans orphans',
        () async {
      final media1 = MediaStorageService(
        rootDirOverride: Directory(p.join(tempDir.path, 'app1')),
      );
      final srcImage = File(p.join(tempDir.path, 'sample.jpg'));
      await srcImage.writeAsBytes([1, 2, 3, 4, 5, 6, 7, 8]);

      final savedRelPath = await media1.saveCompressedImage(srcImage.path);
      final orphanRelPath = await media1.saveCompressedImage(srcImage.path);

      final cats = await repo.getCategories();
      await repo.saveReview(
        categoryId: cats.first.id,
        shopName: '山野茶社',
        shopArea: '西湖',
        productName: '龙井冷萃',
        price: 28,
        rating: 5.0,
        verdict: ReviewVerdict.mustBuyAgain,
        praises: ['清香回甘'],
        imageRelativePaths: [savedRelPath],
      );

      // 清理孤儿图片
      final refs = await repo.getAllReferencedImagePaths();
      final removed = await media1.cleanOrphanImages(refs);
      expect(removed, 1);
      expect(await (await media1.resolveFile(orphanRelPath)).exists(), isFalse);
      expect(await (await media1.resolveFile(savedRelPath)).exists(), isTrue);

      // 导出 ZIP
      final backupService1 = BackupService(
        repository: repo,
        mediaStorage: media1,
      );
      final zipFile = await backupService1.createBackupZip(outputDir: tempDir);
      expect(await zipFile.exists(), isTrue);

      // 导入到全新数据库与新目录
      final db2 = await AppDatabase.openAtPath(
        inMemoryDatabasePath,
        factory: databaseFactoryFfi,
        seedDefaults: false,
      );
      final repo2 = ReviewRepository(db2);
      final media2 = MediaStorageService(
        rootDirOverride: Directory(p.join(tempDir.path, 'app2')),
      );
      final backupService2 = BackupService(
        repository: repo2,
        mediaStorage: media2,
      );

      final result = await backupService2.importBackupZip(zipFile);
      expect(result.categoriesCount, 8);
      expect(result.shopsCount, 1);
      expect(result.reviewsCount, 1);
      expect(result.imagesCount, 1);

      final restoredReviews = await repo2.getReviews();
      expect(restoredReviews.length, 1);
      expect(restoredReviews.first.productName, '龙井冷萃');
      expect(restoredReviews.first.images.length, 1);
      final restoredImgFile = await media2.resolveFile(
        restoredReviews.first.images.first.relativePath,
      );
      expect(await restoredImgFile.exists(), isTrue);

      await db2.close();
    });

    test('formats list prices up to 5 digits with ellipsis on overflow', () {
      expect(AppFormatters.formatListPrice(18), '¥18');
      expect(AppFormatters.formatListPrice(18.5), '¥18.5');
      expect(AppFormatters.formatListPrice(12345), '¥12345');
      expect(AppFormatters.formatListPrice(999.99), '¥999.99');
      expect(AppFormatters.formatListPrice(123456), '¥12345...');
      expect(AppFormatters.formatListPrice(12345.67), '¥12345...');
      expect(AppFormatters.formatListPrice(9999999), '¥99999...');
      expect(
        AppFormatters.formatListPrice(double.parse('9223372036854775807')),
        '¥92233...',
      );
    });

    test('cleans orphan shops on deleteReview and avoids immediate repeats in random picker',
        () async {
      final cats = await repo.getCategories();
      final r1 = await repo.saveReview(
        categoryId: cats.first.id,
        shopName: '小院面馆',
        productName: '番茄牛腩面',
        price: 32,
        rating: 4.5,
        verdict: ReviewVerdict.mustBuyAgain,
      );
      final r2 = await repo.saveReview(
        categoryId: cats.first.id,
        shopName: '转角奶茶',
        productName: '芝士葡萄',
        price: 19,
        rating: 4.5,
        verdict: ReviewVerdict.worthTrying,
      );

      // 全部店铺聚合
      final summaries = await repo.getAllShopSummaries();
      expect(summaries.length, 2);

      // 排除 r1 后必定抽中 r2
      final nextPick = await repo.pickRandomReview(
        minRating: 4.0,
        excludeReviewId: r1.id,
      );
      expect(nextPick?.id, r2.id);

      // 删除 r1 后，关联的孤儿店铺「小院面馆」自动清理
      await repo.deleteReview(r1.id);
      expect(await repo.getShopById(r1.shopId), isNull);
      expect(await repo.getShopById(r2.shopId), isNotNull);
    });

    test('linked draft keeps published review, supports overwrite & publish-as-new, and preserves follow-ups',
        () async {
      final cats = await repo.getCategories();
      final published = await repo.saveReview(
        categoryId: cats.first.id,
        shopName: '森林烘焙',
        productName: '抹茶可颂',
        price: 22,
        rating: 4.0,
        verdict: ReviewVerdict.worthTrying,
      );
      // 添加追评，验证覆盖更新时不会误删追评
      final fu = await repo.addFollowUp(
        reviewId: published.id,
        content: '刚出炉超级酥脆',
      );

      // 1. 将已发布点评存入草稿：原已发布点评保持不变，草稿与之关联
      final draft = await repo.saveDraftForPublishedReview(
        sourceReviewId: published.id,
        categoryId: cats.first.id,
        shopName: '森林烘焙',
        productName: '抹茶可颂（修订版）',
        price: 24,
        rating: 4.5,
        verdict: ReviewVerdict.mustBuyAgain,
        note: '二刷涨价两块但更香',
      );
      expect(draft.isDraft, isTrue);
      expect(draft.sourceReviewId, published.id);
      expect(draft.id, isNot(published.id));

      // 原已发布点评未被改动，且店铺点评列表不包含草稿
      final originalStillThere = await repo.getReviewById(published.id);
      expect(originalStillThere?.productName, '抹茶可颂');
      expect(originalStillThere?.isDraft, isFalse);
      expect((await repo.getReviews()).length, 1);
      expect((await repo.getReviews(shopId: published.shopId)).length, 1);

      // 草稿箱搜索仅返回草稿
      expect((await repo.getDrafts()).length, 1);
      expect((await repo.getDrafts(query: '修订版')).length, 1);
      expect((await repo.getDrafts(query: '不存在的词')).isEmpty, isTrue);

      // 通过原点评 ID 可查到关联草稿
      final foundDraft = await repo.getDraftBySourceReviewId(published.id);
      expect(foundDraft?.id, draft.id);

      // 2. 选择「覆盖原点评」发布：原点评更新、追评保留、草稿删除
      final overwritten = await repo.publishDraftOverwrite(
        draftId: draft.id,
        targetReviewId: published.id,
        categoryId: cats.first.id,
        shopName: '森林烘焙',
        productName: '抹茶可颂（修订版）',
        price: 24,
        rating: 4.5,
        verdict: ReviewVerdict.mustBuyAgain,
      );
      expect(overwritten.id, published.id);
      expect(overwritten.productName, '抹茶可颂（修订版）');
      expect(overwritten.isDraft, isFalse);
      expect(overwritten.sourceReviewId, isNull);
      expect(overwritten.followUps.length, 1);
      expect(overwritten.followUps.first.id, fu.id);
      expect(await repo.getDraftCount(), 0);
      expect(await repo.getReviewById(draft.id), isNull);

      // 3. 再次存草稿并选择「作为新点评发布」：原点评不变，新增一条已发布点评
      final draft2 = await repo.saveDraftForPublishedReview(
        sourceReviewId: published.id,
        categoryId: cats.first.id,
        shopName: '森林烘焙',
        productName: '焙茶可颂',
        price: 25,
        rating: 5.0,
        verdict: ReviewVerdict.amazing,
      );
      final publishedNew = await repo.publishDraftAsNew(
        draftId: draft2.id,
        categoryId: cats.first.id,
        shopName: '森林烘焙',
        productName: '焙茶可颂',
        price: 25,
        rating: 5.0,
        verdict: ReviewVerdict.amazing,
      );
      expect(publishedNew.isDraft, isFalse);
      expect(publishedNew.sourceReviewId, isNull);
      expect((await repo.getReviews()).length, 2);
      expect(await repo.getDraftCount(), 0);
      expect((await repo.getReviewById(published.id))?.productName, '抹茶可颂（修订版）');

      // 4. 删除已发布点评时，关联草稿自动解绑而不被误删
      final draft3 = await repo.saveDraftForPublishedReview(
        sourceReviewId: publishedNew.id,
        categoryId: cats.first.id,
        shopName: '森林烘焙',
        productName: '焙茶可颂草稿',
        rating: 4.5,
        verdict: ReviewVerdict.worthTrying,
      );
      await repo.deleteReview(publishedNew.id);
      final unlinkedDraft = await repo.getReviewById(draft3.id);
      expect(unlinkedDraft, isNotNull);
      expect(unlinkedDraft!.isDraft, isTrue);
      expect(unlinkedDraft.sourceReviewId, isNull);
    });

    test('wishlist CRUD, priority ordering, completion, deletion, and ZIP backup roundtrip',
        () async {
      final cats = await repo.getCategories();
      final w1 = await repo.saveWishlistItem(
        type: WishlistType.place,
        title: '小众书店咖啡',
        categoryId: cats.first.id,
        priority: WishlistPriority.casual,
        shopOrBrand: '木叶书房',
        area: '鼓楼',
        budget: 45,
        note: '周末看书发呆',
      );
      final w2 = await repo.saveWishlistItem(
        type: WishlistType.item,
        title: '降噪耳机',
        priority: WishlistPriority.high,
        shopOrBrand: 'Sony',
        locationOrChannel: '官方旗舰店',
        budget: 1899,
      );

      // 按优先级排序：超想去/必入排在前面
      final pending = await repo.getWishlistItems(completed: false);
      expect(pending.length, 2);
      expect(pending.first.id, w2.id);

      // 按类型与关键词过滤
      final placesOnly = await repo.getWishlistItems(
        completed: false,
        type: WishlistType.place,
      );
      expect(placesOnly.length, 1);
      expect(placesOnly.first.id, w1.id);

      final searchRes = await repo.getWishlistItems(
        completed: false,
        query: '旗舰店',
      );
      expect(searchRes.length, 1);
      expect(searchRes.first.id, w2.id);

      // 标记完成并关联点评
      final review = await repo.saveReview(
        categoryId: cats.first.id,
        shopName: '木叶书房',
        productName: '小众书店咖啡',
        rating: 4.5,
        verdict: ReviewVerdict.worthTrying,
      );
      await repo.markWishlistCompleted(w1.id, linkedReviewId: review.id);

      final counts = await repo.getWishlistCounts();
      expect(counts.pending, 1);
      expect(counts.completed, 1);

      // 备份并还原到全新数据库，验证心愿单完整保留
      final media1 = MediaStorageService(
        rootDirOverride: Directory(p.join(tempDir.path, 'wish_app1')),
      );
      final backupZip = await BackupService(
        repository: repo,
        mediaStorage: media1,
      ).createBackupZip(outputDir: tempDir);

      final db2 = await AppDatabase.openAtPath(
        p.join(tempDir.path, 'wish_restore.db'),
        factory: databaseFactoryFfi,
        seedDefaults: false,
      );
      final repo2 = ReviewRepository(db2);
      final media2 = MediaStorageService(
        rootDirOverride: Directory(p.join(tempDir.path, 'wish_app2')),
      );
      await BackupService(
        repository: repo2,
        mediaStorage: media2,
      ).importBackupZip(backupZip);

      final restoredCounts = await repo2.getWishlistCounts();
      expect(restoredCounts.pending, 1);
      expect(restoredCounts.completed, 1);
      await db2.close();

      // 删除已完成心愿不会影响原已发布点评
      await repo.deleteWishlistItem(w1.id);
      expect(await repo.getWishlistItemById(w1.id), isNull);
      expect(await repo.getReviewById(review.id), isNotNull);

      // 清空已实现
      await repo.markWishlistCompleted(w2.id);
      expect(await repo.clearCompletedWishlistItems(), 1);
      expect((await repo.getWishlistCounts()).completed, 0);
    });

    test('BillAnalytics computes monthly, yearly, MoM delta, value insights, and excludes drafts/unpriced',
        () async {
      final cats = await repo.getCategories();
      final catMap = {for (final c in cats) c.id: c};
      final foodId = cats.first.id;
      final cafeId = cats[1].id;

      // 当月好评（¥120）与踩雷（¥30）
      await repo.saveReview(
        categoryId: foodId,
        shopName: '花间小馆',
        productName: '松露意面',
        price: 120,
        rating: 4.5,
        verdict: ReviewVerdict.mustBuyAgain,
        visitedAt: DateTime(2026, 12, 18),
      );
      await repo.saveReview(
        categoryId: cafeId,
        shopName: '街角饮品',
        productName: '超甜果茶',
        price: 30,
        rating: 2.0,
        verdict: ReviewVerdict.avoid,
        visitedAt: DateTime(2026, 12, 10),
      );
      // 上月消费（¥100）
      await repo.saveReview(
        categoryId: cafeId,
        shopName: '清风咖啡',
        productName: '瑰夏手冲',
        price: 100,
        rating: 5.0,
        verdict: ReviewVerdict.amazing,
        visitedAt: DateTime(2026, 11, 20),
      );
      // 草稿与无价记录（均应被排除）
      await repo.saveReview(
        categoryId: foodId,
        shopName: '草稿店',
        productName: '草稿商品',
        price: 999,
        rating: 4.0,
        verdict: ReviewVerdict.worthTrying,
        isDraft: true,
        visitedAt: DateTime(2026, 12, 19),
      );
      await repo.saveReview(
        categoryId: foodId,
        shopName: '无价店',
        productName: '赠品',
        rating: 4.0,
        verdict: ReviewVerdict.worthTrying,
        visitedAt: DateTime(2026, 12, 19),
      );

      final published = await repo.getReviews();

      // 月度账单（2026年12月）
      final decBill = BillAnalytics.compute(
        publishedReviews: published,
        categoryMap: catMap,
        period: BillPeriod.month,
        year: 2026,
        month: 12,
        now: DateTime(2026, 12, 25),
      );
      expect(decBill.totalSpent, 150);
      expect(decBill.yearTotalSpent, 250);
      expect(decBill.previousMonthSpent, 100);
      expect(decBill.monthOverMonthDelta, 50);
      expect(decBill.count, 2);
      expect(decBill.averagePerItem, 75);
      expect(decBill.positiveSpent, 120);
      expect(decBill.avoidSpent, 30);
      expect(decBill.mostExpensive?.productName, '松露意面');
      expect(decBill.trendPoints.length, 6);
      expect(decBill.categoryBreakdown.length, 2);
      expect(decBill.categoryBreakdown.first.amount, 120);

      // 年度账单（2026年）
      final yearBill = BillAnalytics.compute(
        publishedReviews: published,
        categoryMap: catMap,
        period: BillPeriod.year,
        year: 2026,
        month: 12,
        sort: BillDetailSort.amount,
        now: DateTime(2026, 12, 25),
      );
      expect(yearBill.totalSpent, 250);
      expect(yearBill.count, 3);
      expect(yearBill.trendPoints.length, 12);
      expect(yearBill.items.first.productName, '松露意面');
      expect(yearBill.items.last.productName, '超甜果茶');
    });

    test('saves videos with 200MB limit, preserves/cleans sidecar thumbnails, and includes them in ZIP backup',
        () async {
      final media1 = MediaStorageService(
        rootDirOverride: Directory(p.join(tempDir.path, 'vid_app1')),
      );

      expect(MediaStorageService.isVideoPath('review_images/demo.mp4'), isTrue);
      expect(MediaStorageService.isVideoPath('review_images/demo.MOV'), isTrue);
      expect(MediaStorageService.isVideoPath('review_images/demo.jpg'), isFalse);
      expect(
        MediaStorageService.isVideoThumbnailPath('review_images/demo.mp4.thumb.jpg'),
        isTrue,
      );

      // 超过 200MB 的视频应抛出 VideoTooLargeException
      final hugeVideo = File(p.join(tempDir.path, 'huge.mp4'));
      final raf = await hugeVideo.open(mode: FileMode.write);
      await raf.truncate(MediaStorageService.maxVideoBytes + 1);
      await raf.close();
      await expectLater(
        () => media1.saveVideo(hugeVideo.path),
        throwsA(isA<VideoTooLargeException>()),
      );

      // 正常视频落盘并模拟生成首帧封面
      final srcVideo = File(p.join(tempDir.path, 'clip.mp4'));
      await srcVideo.writeAsBytes([0, 0, 0, 24, 102, 116, 121, 112]);
      final savedVideoRel = await media1.saveVideo(srcVideo.path);
      expect(MediaStorageService.isVideoPath(savedVideoRel), isTrue);

      final thumbRel =
          MediaStorageService.videoThumbnailRelativePath(savedVideoRel);
      final thumbFile = await media1.resolveFile(thumbRel);
      await thumbFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);

      // 将视频放在首位作为点评封面
      final cats = await repo.getCategories();
      await repo.saveReview(
        categoryId: cats.first.id,
        shopName: '光影餐吧',
        productName: '火焰牛排',
        rating: 4.5,
        verdict: ReviewVerdict.mustBuyAgain,
        imageRelativePaths: [savedVideoRel],
      );

      // 清理孤儿文件时不会误删引用视频的首帧缩略图
      final refs = await repo.getAllReferencedImagePaths();
      expect(await media1.cleanOrphanImages(refs), 0);
      expect(await thumbFile.exists(), isTrue);

      // 导出并导入到新环境：视频和首帧封面一并还原，且媒体计数不重复计入封面
      final backup1 = BackupService(repository: repo, mediaStorage: media1);
      final zipFile = await backup1.createBackupZip(outputDir: tempDir);

      final db2 = await AppDatabase.openAtPath(
        inMemoryDatabasePath,
        factory: databaseFactoryFfi,
        seedDefaults: false,
      );
      final repo2 = ReviewRepository(db2);
      final media2 = MediaStorageService(
        rootDirOverride: Directory(p.join(tempDir.path, 'vid_app2')),
      );
      final backup2 = BackupService(repository: repo2, mediaStorage: media2);
      final result = await backup2.importBackupZip(zipFile);

      expect(result.imagesCount, 1);
      expect(await (await media2.resolveFile(savedVideoRel)).exists(), isTrue);
      expect(await (await media2.resolveFile(thumbRel)).exists(), isTrue);

      // 删除所有引用后，孤儿清理同时删除视频及其首帧封面
      expect(await media1.cleanOrphanImages(const {}), 2);
      expect(await thumbFile.exists(), isFalse);

      await db2.close();
    });
  });
}
