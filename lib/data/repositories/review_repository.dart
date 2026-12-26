import 'dart:convert';
import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../models/category_model.dart';
import '../models/review_model.dart';
import '../models/shop_model.dart';
import '../models/wishlist_model.dart';

class ReviewRepository {
  ReviewRepository(this._db);

  final Database _db;
  static const _uuid = Uuid();

  // ==================== Categories ====================

  Future<List<CategoryModel>> getCategories() async {
    final rows = await _db.query(
      'categories',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<CategoryModel> saveCategory({
    String? id,
    required String name,
    required String iconKey,
    required int colorValue,
    required List<String> subDimensions,
    int? sortOrder,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('分类名称不能为空');
    }

    // 不允许创建或重命名为同名分类（忽略首尾空格与英文字母大小写）
    final duplicateRows = await _db.query(
      'categories',
      columns: ['id'],
      where: id != null
          ? 'LOWER(TRIM(name)) = LOWER(?) AND id != ?'
          : 'LOWER(TRIM(name)) = LOWER(?)',
      whereArgs: id != null ? [cleanName, id] : [cleanName],
      limit: 1,
    );
    if (duplicateRows.isNotEmpty) {
      throw StateError('已存在同名分类「$cleanName」，请换一个名称');
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final cleanDims = subDimensions
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();

    if (id != null) {
      final updated = await _db.transaction<CategoryModel?>((txn) async {
        final existing = await txn.query(
          'categories',
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (existing.isEmpty) return null;

        final old = CategoryModel.fromMap(existing.first);
        final next = old.copyWith(
          name: cleanName,
          iconKey: iconKey,
          colorValue: colorValue,
          subDimensions: cleanDims,
          sortOrder: sortOrder ?? old.sortOrder,
        );
        await txn.update(
          'categories',
          next.toMap(),
          where: 'id = ?',
          whereArgs: [id],
        );

        final allowedDims = cleanDims.toSet();
        final hasRemovedDimension =
            old.subDimensions.any((d) => !allowedDims.contains(d));
        if (hasRemovedDimension) {
          await _pruneReviewSubScoresInTxn(
            txn,
            categoryId: id,
            allowedDimensions: allowedDims,
          );
        }
        return next;
      });
      if (updated != null) return updated;
    }

    final existingCats = await getCategories();
    final nextOrder = sortOrder ??
        (existingCats.isEmpty
            ? 0
            : existingCats.map((e) => e.sortOrder).reduce(max) + 1);

    final created = CategoryModel(
      id: id ?? _uuid.v4(),
      name: cleanName,
      iconKey: iconKey,
      colorValue: colorValue,
      subDimensions: cleanDims,
      sortOrder: nextOrder,
      createdAt: now,
    );
    await _db.insert('categories', created.toMap());
    return created;
  }

  /// 清理指定分类下点评中已不存在于 [allowedDimensions] 的子维度评分
  Future<void> _pruneReviewSubScoresInTxn(
    Transaction txn, {
    required String categoryId,
    required Set<String> allowedDimensions,
  }) async {
    final rows = await txn.query(
      'reviews',
      columns: ['id', 'sub_scores_json'],
      where: 'category_id = ?',
      whereArgs: [categoryId],
    );
    for (final row in rows) {
      final raw = row['sub_scores_json'] as String? ?? '{}';
      if (raw.isEmpty || raw == '{}') continue;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) continue;

      final filtered = <String, double>{};
      var changed = false;
      for (final entry in decoded.entries) {
        final key = entry.key.toString();
        if (allowedDimensions.contains(key)) {
          final val = entry.value;
          if (val is num) {
            filtered[key] = val.toDouble();
          }
        } else {
          changed = true;
        }
      }
      if (changed) {
        await txn.update(
          'reviews',
          {'sub_scores_json': jsonEncode(filtered)},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    }
  }

  Future<void> reorderCategories(List<CategoryModel> ordered) async {
    final batch = _db.batch();
    for (var i = 0; i < ordered.length; i++) {
      batch.update(
        'categories',
        {'sort_order': i},
        where: 'id = ?',
        whereArgs: [ordered[i].id],
      );
    }
    await batch.commit(noResult: true);
  }

  /// 删除分类；如果分类下有点评，自动迁移至 fallbackCategoryId 并同步清理不匹配的子维度评分
  Future<void> deleteCategory(
    String categoryId, {
    String? fallbackCategoryId,
  }) async {
    await _db.transaction((txn) async {
      final countResult = await txn.rawQuery(
        'SELECT COUNT(*) as c FROM reviews WHERE category_id = ?',
        [categoryId],
      );
      final count = Sqflite.firstIntValue(countResult) ?? 0;
      if (count > 0) {
        if (fallbackCategoryId == null || fallbackCategoryId == categoryId) {
          throw StateError('该分类下仍有 $count 条点评，请先选择迁移目标分类');
        }
        final fallbackRows = await txn.query(
          'categories',
          where: 'id = ?',
          whereArgs: [fallbackCategoryId],
          limit: 1,
        );
        if (fallbackRows.isEmpty) {
          throw StateError('目标分类不存在');
        }
        final fallbackDims =
            CategoryModel.fromMap(fallbackRows.first).subDimensions.toSet();
        await _pruneReviewSubScoresInTxn(
          txn,
          categoryId: categoryId,
          allowedDimensions: fallbackDims,
        );
        await txn.update(
          'reviews',
          {'category_id': fallbackCategoryId},
          where: 'category_id = ?',
          whereArgs: [categoryId],
        );
      }
      await txn.update(
        'wishlist_items',
        {'category_id': fallbackCategoryId},
        where: 'category_id = ?',
        whereArgs: [categoryId],
      );
      await txn.delete(
        'categories',
        where: 'id = ?',
        whereArgs: [categoryId],
      );
    });
  }

  // ==================== Shops ====================

  Future<List<ShopModel>> getShops() async {
    final rows = await _db.query('shops', orderBy: 'updated_at DESC');
    return rows.map(ShopModel.fromMap).toList();
  }

  Future<ShopModel?> getShopById(String shopId) async {
    final rows = await _db.query(
      'shops',
      where: 'id = ?',
      whereArgs: [shopId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ShopModel.fromMap(rows.first);
  }

  Future<List<String>> getDistinctAreas() async {
    final rows = await _db.rawQuery(
      "SELECT DISTINCT area FROM shops WHERE TRIM(area) != '' ORDER BY updated_at DESC",
    );
    return rows
        .map((e) => (e['area'] as String?)?.trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
  }

  /// 按店铺名查找或新建/更新店铺，实现同店复用
  Future<ShopModel> findOrUpsertShop({
    String? shopId,
    required String name,
    String area = '',
    String address = '',
    String note = '',
  }) async {
    final cleanName = name.trim();
    final cleanArea = area.trim();
    final cleanAddress = address.trim();
    final cleanNote = note.trim();
    final now = DateTime.now().millisecondsSinceEpoch;

    ShopModel? existing;
    if (shopId != null) {
      existing = await getShopById(shopId);
    }
    if (existing == null) {
      final rows = await _db.query(
        'shops',
        where: 'LOWER(TRIM(name)) = LOWER(?)',
        whereArgs: [cleanName],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        existing = ShopModel.fromMap(rows.first);
      }
    }

    if (existing != null) {
      final updated = existing.copyWith(
        name: cleanName,
        area: cleanArea.isNotEmpty ? cleanArea : existing.area,
        address: cleanAddress.isNotEmpty ? cleanAddress : existing.address,
        note: cleanNote.isNotEmpty ? cleanNote : existing.note,
        updatedAt: now,
      );
      await _db.update(
        'shops',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [existing.id],
      );
      return updated;
    }

    final created = ShopModel(
      id: _uuid.v4(),
      name: cleanName,
      area: cleanArea,
      address: cleanAddress,
      note: cleanNote,
      createdAt: now,
      updatedAt: now,
    );
    await _db.insert('shops', created.toMap());
    return created;
  }

  Future<ShopModel> updateShop(ShopModel shop) async {
    final updated = shop.copyWith(
      name: shop.name.trim(),
      area: shop.area.trim(),
      address: shop.address.trim(),
      note: shop.note.trim(),
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _db.update(
      'shops',
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [updated.id],
    );
    return updated;
  }

  // ==================== Reviews ====================

  Future<List<ReviewModel>> getReviews({
    ReviewFilter filter = const ReviewFilter(),
    String? shopId,
  }) async {
    final categories = await getCategories();
    final shops = await getShops();
    final catMap = {for (final c in categories) c.id: c};
    final shopMap = {for (final s in shops) s.id: s};

    final reviewRows = await _db.query(
      'reviews',
      where: shopId != null ? 'shop_id = ?' : null,
      whereArgs: shopId != null ? [shopId] : null,
      orderBy: 'visited_at DESC, created_at DESC',
    );

    if (reviewRows.isEmpty) return [];

    final imageRows = await _db.query(
      'review_images',
      orderBy: 'sort_order ASC',
    );
    final followUpRows = await _db.query(
      'review_followups',
      orderBy: 'created_at DESC',
    );

    final imagesByReview = <String, List<ReviewImageModel>>{};
    for (final row in imageRows) {
      final img = ReviewImageModel.fromMap(row);
      imagesByReview.putIfAbsent(img.reviewId, () => []).add(img);
    }

    final followUpsByReview = <String, List<ReviewFollowUpModel>>{};
    for (final row in followUpRows) {
      final fu = ReviewFollowUpModel.fromMap(row);
      followUpsByReview.putIfAbsent(fu.reviewId, () => []).add(fu);
    }

    final all = reviewRows.map((row) {
      final id = row['id'] as String;
      return ReviewModel.fromMap(
        row,
        category: catMap[row['category_id'] as String],
        shop: shopMap[row['shop_id'] as String],
        images: imagesByReview[id] ?? const [],
        followUps: followUpsByReview[id] ?? const [],
      );
    }).toList();

    final queryLower = filter.query.trim().toLowerCase();
    final areaLower = filter.area.trim().toLowerCase();

    final filtered = all.where((r) {
      if (r.isDraft) return false;
      if (filter.categoryId != null && r.categoryId != filter.categoryId) {
        return false;
      }
      if (filter.verdicts.isNotEmpty && !filter.verdicts.contains(r.verdict)) {
        return false;
      }
      if (filter.minRating != null && r.rating < filter.minRating!) {
        return false;
      }
      if (filter.maxPrice != null) {
        if (r.price == null || r.price! > filter.maxPrice!) return false;
      }
      if (areaLower.isNotEmpty) {
        final loc = '${r.shop?.area ?? ''} ${r.shop?.address ?? ''}'.toLowerCase();
        if (!loc.contains(areaLower)) return false;
      }
      if (queryLower.isNotEmpty) {
        final haystack = [
          r.productName,
          r.shop?.name ?? '',
          r.shop?.area ?? '',
          r.shop?.address ?? '',
          r.note,
          ...r.praises,
          ...r.complaints,
        ].join(' ').toLowerCase();
        if (!haystack.contains(queryLower)) return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (filter.sortBy) {
        case ReviewSortBy.latest:
          final cmp = b.visitedAt.compareTo(a.visitedAt);
          return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
        case ReviewSortBy.oldest:
          final cmp = a.visitedAt.compareTo(b.visitedAt);
          return cmp != 0 ? cmp : a.createdAt.compareTo(b.createdAt);
        case ReviewSortBy.highestRating:
          final cmp = b.rating.compareTo(a.rating);
          return cmp != 0 ? cmp : b.visitedAt.compareTo(a.visitedAt);
        case ReviewSortBy.lowestRating:
          final cmp = a.rating.compareTo(b.rating);
          return cmp != 0 ? cmp : b.visitedAt.compareTo(a.visitedAt);
        case ReviewSortBy.lowestPrice:
          final pa = a.price ?? double.infinity;
          final pb = b.price ?? double.infinity;
          return pa.compareTo(pb);
        case ReviewSortBy.highestPrice:
          final pa = a.price ?? -1;
          final pb = b.price ?? -1;
          return pb.compareTo(pa);
      }
    });

    return filtered;
  }

  /// 获取草稿箱列表（按最近编辑时间倒序，仅支持关键词搜索）
  Future<List<ReviewModel>> getDrafts({String query = ''}) async {
    final categories = await getCategories();
    final shops = await getShops();
    final catMap = {for (final c in categories) c.id: c};
    final shopMap = {for (final s in shops) s.id: s};

    final draftRows = await _db.query(
      'reviews',
      where: 'is_draft = 1',
      orderBy: 'updated_at DESC, created_at DESC',
    );
    if (draftRows.isEmpty) return [];

    final imageRows = await _db.query(
      'review_images',
      orderBy: 'sort_order ASC',
    );
    final imagesByReview = <String, List<ReviewImageModel>>{};
    for (final row in imageRows) {
      final img = ReviewImageModel.fromMap(row);
      imagesByReview.putIfAbsent(img.reviewId, () => []).add(img);
    }

    final drafts = draftRows.map((row) {
      final id = row['id'] as String;
      return ReviewModel.fromMap(
        row,
        category: catMap[row['category_id'] as String],
        shop: shopMap[row['shop_id'] as String],
        images: imagesByReview[id] ?? const [],
      );
    }).toList();

    final queryLower = query.trim().toLowerCase();
    if (queryLower.isEmpty) return drafts;

    return drafts.where((r) {
      final haystack = [
        r.productName,
        r.category?.name ?? '',
        r.shop?.name ?? '',
        r.shop?.area ?? '',
        r.shop?.address ?? '',
        r.note,
        ...r.praises,
        ...r.complaints,
      ].join(' ').toLowerCase();
      return haystack.contains(queryLower);
    }).toList();
  }

  /// 查找与某条已发布点评关联的草稿
  Future<ReviewModel?> getDraftBySourceReviewId(String sourceReviewId) async {
    final rows = await _db.query(
      'reviews',
      columns: ['id'],
      where: 'is_draft = 1 AND source_review_id = ?',
      whereArgs: [sourceReviewId],
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return getReviewById(rows.first['id'] as String);
  }

  Future<ReviewModel?> getReviewById(String id) async {
    final rows = await _db.query(
      'reviews',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;

    final catRows = await _db.query(
      'categories',
      where: 'id = ?',
      whereArgs: [row['category_id']],
      limit: 1,
    );
    final shopRows = await _db.query(
      'shops',
      where: 'id = ?',
      whereArgs: [row['shop_id']],
      limit: 1,
    );
    final imgRows = await _db.query(
      'review_images',
      where: 'review_id = ?',
      whereArgs: [id],
      orderBy: 'sort_order ASC',
    );
    final fuRows = await _db.query(
      'review_followups',
      where: 'review_id = ?',
      whereArgs: [id],
      orderBy: 'created_at DESC',
    );

    return ReviewModel.fromMap(
      row,
      category: catRows.isNotEmpty ? CategoryModel.fromMap(catRows.first) : null,
      shop: shopRows.isNotEmpty ? ShopModel.fromMap(shopRows.first) : null,
      images: imgRows.map(ReviewImageModel.fromMap).toList(),
      followUps: fuRows.map(ReviewFollowUpModel.fromMap).toList(),
    );
  }

  Future<void> _cleanupOrphanShop(Transaction txn, String? shopId) async {
    if (shopId == null) return;
    final remaining = Sqflite.firstIntValue(
          await txn.rawQuery(
            'SELECT COUNT(*) FROM reviews WHERE shop_id = ?',
            [shopId],
          ),
        ) ??
        0;
    if (remaining == 0) {
      await txn.delete('shops', where: 'id = ?', whereArgs: [shopId]);
    }
  }

  Future<ReviewModel> saveReview({
    String? id,
    required String categoryId,
    required String shopName,
    String shopArea = '',
    String shopAddress = '',
    String? existingShopId,
    required String productName,
    double? price,
    required double rating,
    required ReviewVerdict verdict,
    List<String> praises = const [],
    List<String> complaints = const [],
    Map<String, double> subScores = const {},
    String note = '',
    bool isDraft = false,
    String? sourceReviewId,
    bool resetCreatedAt = false,
    DateTime? visitedAt,
    List<String> imageRelativePaths = const [],
  }) async {
    final shop = await findOrUpsertShop(
      shopId: existingShopId,
      name: shopName,
      area: shopArea,
      address: shopAddress,
    );

    final now = DateTime.now().millisecondsSinceEpoch;
    final visitMillis = (visitedAt ?? DateTime.now()).millisecondsSinceEpoch;
    final reviewId = id ?? _uuid.v4();
    final effectiveSourceId = isDraft ? sourceReviewId : null;

    final cleanPraises = praises.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final cleanComplaints = complaints.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

    await _db.transaction((txn) async {
      final existing = await txn.query(
        'reviews',
        columns: ['created_at', 'shop_id'],
        where: 'id = ?',
        whereArgs: [reviewId],
        limit: 1,
      );
      final oldShopId = existing.isNotEmpty
          ? existing.first['shop_id'] as String?
          : null;
      final createdAt = (existing.isNotEmpty && !resetCreatedAt)
          ? (existing.first['created_at'] as num).toInt()
          : now;

      final model = ReviewModel(
        id: reviewId,
        categoryId: categoryId,
        shopId: shop.id,
        productName: productName.trim(),
        price: price,
        rating: rating,
        verdict: verdict,
        praises: cleanPraises,
        complaints: cleanComplaints,
        subScores: subScores,
        note: note.trim(),
        isDraft: isDraft,
        sourceReviewId: effectiveSourceId,
        visitedAt: visitMillis,
        createdAt: createdAt,
        updatedAt: now,
      );

      // 已存在时用 UPDATE，避免 INSERT OR REPLACE 触发 ON DELETE CASCADE 误删追评
      if (existing.isNotEmpty) {
        await txn.update(
          'reviews',
          model.toMap(),
          where: 'id = ?',
          whereArgs: [reviewId],
        );
      } else {
        await txn.insert('reviews', model.toMap());
      }

      await txn.delete(
        'review_images',
        where: 'review_id = ?',
        whereArgs: [reviewId],
      );
      for (var i = 0; i < imageRelativePaths.length; i++) {
        await txn.insert('review_images', {
          'id': _uuid.v4(),
          'review_id': reviewId,
          'relative_path': imageRelativePaths[i],
          'sort_order': i,
        });
      }

      if (oldShopId != null && oldShopId != shop.id) {
        await _cleanupOrphanShop(txn, oldShopId);
      }
    });

    return (await getReviewById(reviewId))!;
  }

  /// 把已发布点评的修改暂存为关联草稿，同时完整保留原已发布点评
  Future<ReviewModel> saveDraftForPublishedReview({
    required String sourceReviewId,
    required String categoryId,
    required String shopName,
    String shopArea = '',
    String shopAddress = '',
    String? existingShopId,
    required String productName,
    double? price,
    required double rating,
    required ReviewVerdict verdict,
    List<String> praises = const [],
    List<String> complaints = const [],
    Map<String, double> subScores = const {},
    String note = '',
    DateTime? visitedAt,
    List<String> imageRelativePaths = const [],
  }) async {
    final existingDraft = await getDraftBySourceReviewId(sourceReviewId);
    return saveReview(
      id: existingDraft?.id,
      categoryId: categoryId,
      shopName: shopName,
      shopArea: shopArea,
      shopAddress: shopAddress,
      existingShopId: existingShopId,
      productName: productName,
      price: price,
      rating: rating,
      verdict: verdict,
      praises: praises,
      complaints: complaints,
      subScores: subScores,
      note: note,
      isDraft: true,
      sourceReviewId: sourceReviewId,
      visitedAt: visitedAt,
      imageRelativePaths: imageRelativePaths,
    );
  }

  /// 发布草稿并覆盖其关联的原已发布点评（保留原点评的追评与创建时间，同时删除草稿）
  Future<ReviewModel> publishDraftOverwrite({
    required String draftId,
    required String targetReviewId,
    required String categoryId,
    required String shopName,
    String shopArea = '',
    String shopAddress = '',
    String? existingShopId,
    required String productName,
    double? price,
    required double rating,
    required ReviewVerdict verdict,
    List<String> praises = const [],
    List<String> complaints = const [],
    Map<String, double> subScores = const {},
    String note = '',
    DateTime? visitedAt,
    List<String> imageRelativePaths = const [],
  }) async {
    final shop = await findOrUpsertShop(
      shopId: existingShopId,
      name: shopName,
      area: shopArea,
      address: shopAddress,
    );

    final now = DateTime.now().millisecondsSinceEpoch;
    final visitMillis = (visitedAt ?? DateTime.now()).millisecondsSinceEpoch;
    final cleanPraises = praises.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final cleanComplaints = complaints.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

    await _db.transaction((txn) async {
      final targetRows = await txn.query(
        'reviews',
        columns: ['created_at', 'shop_id'],
        where: 'id = ?',
        whereArgs: [targetReviewId],
        limit: 1,
      );
      final draftRows = await txn.query(
        'reviews',
        columns: ['shop_id'],
        where: 'id = ?',
        whereArgs: [draftId],
        limit: 1,
      );

      final oldTargetShopId = targetRows.isNotEmpty
          ? targetRows.first['shop_id'] as String?
          : null;
      final oldDraftShopId = draftRows.isNotEmpty
          ? draftRows.first['shop_id'] as String?
          : null;
      final createdAt = targetRows.isNotEmpty
          ? (targetRows.first['created_at'] as num).toInt()
          : now;

      final model = ReviewModel(
        id: targetReviewId,
        categoryId: categoryId,
        shopId: shop.id,
        productName: productName.trim(),
        price: price,
        rating: rating,
        verdict: verdict,
        praises: cleanPraises,
        complaints: cleanComplaints,
        subScores: subScores,
        note: note.trim(),
        isDraft: false,
        sourceReviewId: null,
        visitedAt: visitMillis,
        createdAt: createdAt,
        updatedAt: now,
      );

      if (targetRows.isNotEmpty) {
        await txn.update(
          'reviews',
          model.toMap(),
          where: 'id = ?',
          whereArgs: [targetReviewId],
        );
      } else {
        await txn.insert('reviews', model.toMap());
      }

      await txn.delete(
        'review_images',
        where: 'review_id = ?',
        whereArgs: [targetReviewId],
      );
      for (var i = 0; i < imageRelativePaths.length; i++) {
        await txn.insert('review_images', {
          'id': _uuid.v4(),
          'review_id': targetReviewId,
          'relative_path': imageRelativePaths[i],
          'sort_order': i,
        });
      }

      await txn.delete('reviews', where: 'id = ?', whereArgs: [draftId]);

      final shopsToCheck = <String>{
        if (oldTargetShopId != null && oldTargetShopId != shop.id)
          oldTargetShopId,
        if (oldDraftShopId != null && oldDraftShopId != shop.id) oldDraftShopId,
      };
      for (final sid in shopsToCheck) {
        await _cleanupOrphanShop(txn, sid);
      }
    });

    return (await getReviewById(targetReviewId))!;
  }

  /// 将草稿作为一条全新的点评发布（不影响原已发布点评）
  Future<ReviewModel> publishDraftAsNew({
    required String draftId,
    required String categoryId,
    required String shopName,
    String shopArea = '',
    String shopAddress = '',
    String? existingShopId,
    required String productName,
    double? price,
    required double rating,
    required ReviewVerdict verdict,
    List<String> praises = const [],
    List<String> complaints = const [],
    Map<String, double> subScores = const {},
    String note = '',
    DateTime? visitedAt,
    List<String> imageRelativePaths = const [],
  }) {
    return saveReview(
      id: draftId,
      categoryId: categoryId,
      shopName: shopName,
      shopArea: shopArea,
      shopAddress: shopAddress,
      existingShopId: existingShopId,
      productName: productName,
      price: price,
      rating: rating,
      verdict: verdict,
      praises: praises,
      complaints: complaints,
      subScores: subScores,
      note: note,
      isDraft: false,
      sourceReviewId: null,
      resetCreatedAt: true,
      visitedAt: visitedAt,
      imageRelativePaths: imageRelativePaths,
    );
  }

  Future<void> deleteReview(String reviewId) async {
    await _db.transaction((txn) async {
      final rows = await txn.query(
        'reviews',
        columns: ['shop_id'],
        where: 'id = ?',
        whereArgs: [reviewId],
        limit: 1,
      );
      // 若该已发布点评有关联草稿，先解绑以免残留无效引用
      await txn.update(
        'reviews',
        {'source_review_id': null},
        where: 'source_review_id = ?',
        whereArgs: [reviewId],
      );
      // 若有心愿单关联了此点评，先解除链接，保留心愿单本身
      await txn.update(
        'wishlist_items',
        {'linked_review_id': null},
        where: 'linked_review_id = ?',
        whereArgs: [reviewId],
      );
      await txn.delete('reviews', where: 'id = ?', whereArgs: [reviewId]);
      if (rows.isNotEmpty) {
        final shopId = rows.first['shop_id'] as String?;
        await _cleanupOrphanShop(txn, shopId);
      }
    });
  }

  Future<int> getDraftCount() async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) FROM reviews WHERE is_draft = 1',
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  // ==================== Wishlist (心愿单) ====================

  Future<List<WishlistItemModel>> getWishlistItems({
    required bool completed,
    WishlistType? type,
    String query = '',
  }) async {
    final categories = await getCategories();
    final catMap = {for (final c in categories) c.id: c};

    final whereParts = <String>['is_completed = ?'];
    final whereArgs = <Object?>[completed ? 1 : 0];
    if (type != null) {
      whereParts.add('type = ?');
      whereArgs.add(type.key);
    }

    final rows = await _db.query(
      'wishlist_items',
      where: whereParts.join(' AND '),
      whereArgs: whereArgs,
      orderBy: completed
          ? 'completed_at DESC, updated_at DESC'
          : 'updated_at DESC, created_at DESC',
    );

    final items = rows.map((row) {
      final catId = row['category_id'] as String?;
      return WishlistItemModel.fromMap(
        row,
        category: catId != null ? catMap[catId] : null,
      );
    }).toList();

    final queryLower = query.trim().toLowerCase();
    final filtered = queryLower.isEmpty
        ? items
        : items.where((w) {
            final haystack = [
              w.title,
              w.shopOrBrand,
              w.area,
              w.locationOrChannel,
              w.note,
              w.category?.name ?? '',
            ].join(' ').toLowerCase();
            return haystack.contains(queryLower);
          }).toList();

    if (!completed) {
      filtered.sort((a, b) {
        final pCmp = b.priority.weight.compareTo(a.priority.weight);
        return pCmp != 0 ? pCmp : b.updatedAt.compareTo(a.updatedAt);
      });
    } else {
      filtered.sort((a, b) {
        final ca = a.completedAt ?? a.updatedAt;
        final cb = b.completedAt ?? b.updatedAt;
        return cb.compareTo(ca);
      });
    }

    return filtered;
  }

  Future<({int pending, int completed})> getWishlistCounts() async {
    final pending = Sqflite.firstIntValue(
          await _db.rawQuery(
            'SELECT COUNT(*) FROM wishlist_items WHERE is_completed = 0',
          ),
        ) ??
        0;
    final completed = Sqflite.firstIntValue(
          await _db.rawQuery(
            'SELECT COUNT(*) FROM wishlist_items WHERE is_completed = 1',
          ),
        ) ??
        0;
    return (pending: pending, completed: completed);
  }

  Future<WishlistItemModel?> getWishlistItemById(String id) async {
    final rows = await _db.query(
      'wishlist_items',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    final catId = row['category_id'] as String?;
    CategoryModel? cat;
    if (catId != null) {
      final catRows = await _db.query(
        'categories',
        where: 'id = ?',
        whereArgs: [catId],
        limit: 1,
      );
      if (catRows.isNotEmpty) {
        cat = CategoryModel.fromMap(catRows.first);
      }
    }
    return WishlistItemModel.fromMap(row, category: cat);
  }

  Future<WishlistItemModel> saveWishlistItem({
    String? id,
    required WishlistType type,
    required String title,
    String? categoryId,
    WishlistPriority priority = WishlistPriority.normal,
    String shopOrBrand = '',
    String area = '',
    String locationOrChannel = '',
    double? budget,
    String note = '',
    List<String> images = const [],
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final itemId = id ?? _uuid.v4();

    final existingRows = await _db.query(
      'wishlist_items',
      where: 'id = ?',
      whereArgs: [itemId],
      limit: 1,
    );
    final existing = existingRows.isNotEmpty
        ? WishlistItemModel.fromMap(existingRows.first)
        : null;

    final model = WishlistItemModel(
      id: itemId,
      type: type,
      title: title.trim(),
      categoryId: categoryId,
      priority: priority,
      shopOrBrand: shopOrBrand.trim(),
      area: area.trim(),
      locationOrChannel: locationOrChannel.trim(),
      budget: budget,
      note: note.trim(),
      images: images,
      isCompleted: existing?.isCompleted ?? false,
      completedAt: existing?.completedAt,
      linkedReviewId: existing?.linkedReviewId,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    if (existing != null) {
      await _db.update(
        'wishlist_items',
        model.toMap(),
        where: 'id = ?',
        whereArgs: [itemId],
      );
    } else {
      await _db.insert('wishlist_items', model.toMap());
    }
    return (await getWishlistItemById(itemId))!;
  }

  Future<void> markWishlistCompleted(
    String id, {
    String? linkedReviewId,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.update(
      'wishlist_items',
      {
        'is_completed': 1,
        'completed_at': now,
        'linked_review_id': ?linkedReviewId,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> reopenWishlistItem(String id) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.update(
      'wishlist_items',
      {
        'is_completed': 0,
        'completed_at': null,
        'linked_review_id': null,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteWishlistItem(String id) async {
    await _db.delete(
      'wishlist_items',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> clearCompletedWishlistItems() async {
    return _db.delete(
      'wishlist_items',
      where: 'is_completed = 1',
    );
  }

  // ==================== Follow-ups (追评) ====================

  Future<ReviewFollowUpModel> addFollowUp({
    required String reviewId,
    required String content,
    double? rating,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final fu = ReviewFollowUpModel(
      id: _uuid.v4(),
      reviewId: reviewId,
      content: content.trim(),
      rating: rating,
      createdAt: now,
    );
    await _db.insert('review_followups', fu.toMap());
    await _db.update(
      'reviews',
      {'updated_at': now},
      where: 'id = ?',
      whereArgs: [reviewId],
    );
    return fu;
  }

  Future<void> deleteFollowUp(String followUpId) async {
    await _db.delete(
      'review_followups',
      where: 'id = ?',
      whereArgs: [followUpId],
    );
  }

  // ==================== Stats & Random Picker ====================

  Future<List<ShopSummary>> getAllShopSummaries() async {
    final published = await getReviews();
    final shopBuckets = <String, List<ReviewModel>>{};
    for (final r in published) {
      if (r.shop != null) {
        shopBuckets.putIfAbsent(r.shopId, () => []).add(r);
      }
    }
    final summaries = shopBuckets.entries.map((entry) {
      final list = entry.value;
      final shop = list.first.shop!;
      final avg = list.fold<double>(0, (s, r) => s + r.rating) / list.length;
      final spent = list.fold<double>(0, (s, r) => s + (r.price ?? 0));
      return ShopSummary(
        shop: shop,
        reviewCount: list.length,
        averageRating: avg,
        totalSpent: spent,
      );
    }).toList()
      ..sort((a, b) {
        final cmp = b.reviewCount.compareTo(a.reviewCount);
        return cmp != 0 ? cmp : b.averageRating.compareTo(a.averageRating);
      });
    return summaries;
  }

  Future<ReviewStats> getStats() async {
    final published = await getReviews();
    final draftCount = await getDraftCount();

    double totalSpent = 0;
    double ratingSum = 0;
    int positiveCount = 0;
    int avoidCount = 0;
    final categoryCounts = <String, int>{};
    final verdictCounts = <ReviewVerdict, int>{};
    final shopBuckets = <String, List<ReviewModel>>{};

    for (final r in published) {
      if (r.price != null) totalSpent += r.price!;
      ratingSum += r.rating;
      if (r.rating >= 4.0 || r.verdict.isPositive) {
        positiveCount++;
      }
      if (r.verdict == ReviewVerdict.avoid || r.rating <= 2.0) {
        avoidCount++;
      }
      categoryCounts[r.categoryId] = (categoryCounts[r.categoryId] ?? 0) + 1;
      verdictCounts[r.verdict] = (verdictCounts[r.verdict] ?? 0) + 1;
      if (r.shop != null) {
        shopBuckets.putIfAbsent(r.shopId, () => []).add(r);
      }
    }

    final topShops = shopBuckets.entries.map((entry) {
      final list = entry.value;
      final shop = list.first.shop!;
      final avg = list.fold<double>(0, (s, r) => s + r.rating) / list.length;
      final spent = list.fold<double>(0, (s, r) => s + (r.price ?? 0));
      return ShopSummary(
        shop: shop,
        reviewCount: list.length,
        averageRating: avg,
        totalSpent: spent,
      );
    }).toList()
      ..sort((a, b) {
        final cmp = b.reviewCount.compareTo(a.reviewCount);
        return cmp != 0 ? cmp : b.averageRating.compareTo(a.averageRating);
      });

    return ReviewStats(
      totalPublished: published.length,
      draftCount: draftCount,
      totalSpent: totalSpent,
      averageRating: published.isEmpty ? 0 : ratingSum / published.length,
      positiveCount: positiveCount,
      avoidCount: avoidCount,
      categoryCounts: categoryCounts,
      verdictCounts: verdictCounts,
      topShops: topShops.take(8).toList(),
    );
  }

  Future<ReviewModel?> pickRandomReview({
    String? categoryId,
    double minRating = 3.5,
    bool excludeAvoid = true,
    String? excludeReviewId,
  }) async {
    final candidates = await getReviews(
      filter: ReviewFilter(
        categoryId: categoryId,
        minRating: minRating,
      ),
    );
    final pool = excludeAvoid
        ? candidates.where((r) => r.verdict != ReviewVerdict.avoid).toList()
        : candidates;
    if (pool.isEmpty) return null;
    if (excludeReviewId != null && pool.length > 1) {
      final filtered = pool.where((r) => r.id != excludeReviewId).toList();
      if (filtered.isNotEmpty) {
        return filtered[Random().nextInt(filtered.length)];
      }
    }
    return pool[Random().nextInt(pool.length)];
  }

  Future<Set<String>> getAllReferencedImagePaths() async {
    final rows = await _db.query('review_images', columns: ['relative_path']);
    final paths = rows.map((r) => r['relative_path'] as String).toSet();

    final wishRows = await _db.query('wishlist_items', columns: ['images_json']);
    for (final row in wishRows) {
      final raw = row['images_json'] as String? ?? '[]';
      final decoded = jsonDecode(raw) as List<dynamic>;
      for (final item in decoded) {
        final p = item.toString();
        if (p.isNotEmpty) paths.add(p);
      }
    }
    return paths;
  }

  // ==================== Export / Import Snapshot ====================

  Future<Map<String, dynamic>> exportSnapshot() async {
    final categories = await _db.query('categories');
    final shops = await _db.query('shops');
    final reviews = await _db.query('reviews');
    final reviewImages = await _db.query('review_images');
    final reviewFollowUps = await _db.query('review_followups');
    final wishlistItems = await _db.query('wishlist_items');

    return {
      'schema_version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'categories': categories,
      'shops': shops,
      'reviews': reviews,
      'review_images': reviewImages,
      'review_followups': reviewFollowUps,
      'wishlist_items': wishlistItems,
    };
  }

  Future<void> importSnapshot(Map<String, dynamic> snapshot) async {
    final categories = (snapshot['categories'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final shops = (snapshot['shops'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final reviews = (snapshot['reviews'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final reviewImages = (snapshot['review_images'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final reviewFollowUps = (snapshot['review_followups'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final wishlistItems = (snapshot['wishlist_items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    await _db.transaction((txn) async {
      await txn.delete('review_followups');
      await txn.delete('review_images');
      await txn.delete('reviews');
      await txn.delete('wishlist_items');
      await txn.delete('shops');
      await txn.delete('categories');

      for (final row in categories) {
        await txn.insert('categories', Map<String, Object?>.from(row));
      }
      for (final row in shops) {
        await txn.insert('shops', Map<String, Object?>.from(row));
      }
      for (final row in reviews) {
        await txn.insert('reviews', Map<String, Object?>.from(row));
      }
      for (final row in reviewImages) {
        await txn.insert('review_images', Map<String, Object?>.from(row));
      }
      for (final row in reviewFollowUps) {
        await txn.insert('review_followups', Map<String, Object?>.from(row));
      }
      for (final row in wishlistItems) {
        await txn.insert('wishlist_items', Map<String, Object?>.from(row));
      }
    });
  }
}
