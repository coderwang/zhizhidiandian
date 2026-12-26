import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../core/database/app_database.dart';
import '../core/utils/backup_service.dart';
import '../core/utils/media_storage_service.dart';
import '../data/models/category_model.dart';
import '../data/models/review_model.dart';
import '../data/models/shop_model.dart';
import '../data/models/wishlist_model.dart';
import '../data/repositories/review_repository.dart';

/// 底部依赖注入（启动时通过 ProviderScope overrides 注入，便于测试替换）
final databaseProvider = Provider<Database>((ref) {
  throw UnimplementedError('databaseProvider must be overridden at startup');
});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden at startup',
  );
});

final mediaStorageProvider = Provider<MediaStorageService>((ref) {
  return MediaStorageService();
});

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return ReviewRepository(db);
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    repository: ref.watch(reviewRepositoryProvider),
    mediaStorage: ref.watch(mediaStorageProvider),
  );
});

/// 数据版本触发器：任意写操作后自增，自动刷新所有派生数据
class DataRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final dataRevisionProvider = NotifierProvider<DataRevisionNotifier, int>(
  DataRevisionNotifier.new,
);

/// 首页筛选状态
class ReviewFilterNotifier extends Notifier<ReviewFilter> {
  @override
  ReviewFilter build() => const ReviewFilter();

  void update(ReviewFilter next) => state = next;

  void setCategory(String? categoryId) {
    state = state.copyWith(
      categoryId: categoryId,
      clearCategory: categoryId == null,
    );
  }

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void resetAdvanced() {
    state = ReviewFilter(
      categoryId: state.categoryId,
      query: state.query,
    );
  }
}

final reviewFilterProvider =
    NotifierProvider<ReviewFilterNotifier, ReviewFilter>(
  ReviewFilterNotifier.new,
);

/// 首页视图模式：true = 瀑布流图文，false = 简洁清单
class IsGridViewNotifier extends Notifier<bool> {
  static const _key = 'home_is_grid_view';

  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getBool(_key) ?? true;
  }

  Future<void> toggle() async {
    state = !state;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_key, state);
  }
}

final isGridViewProvider = NotifierProvider<IsGridViewNotifier, bool>(
  IsGridViewNotifier.new,
);

/// 隐私应用锁开关
class PrivacyLockNotifier extends Notifier<bool> {
  static const _key = 'privacy_lock_enabled';

  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getBool(_key) ?? false;
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_key, enabled);
  }
}

final privacyLockProvider = NotifierProvider<PrivacyLockNotifier, bool>(
  PrivacyLockNotifier.new,
);

/// 分类列表
final categoriesProvider = FutureProvider<List<CategoryModel>>((ref) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getCategories();
});

/// 店铺列表
final shopsProvider = FutureProvider<List<ShopModel>>((ref) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getShops();
});

/// 全部店铺聚合摘要（用于店铺名录）
final allShopSummariesProvider = FutureProvider<List<ShopSummary>>((ref) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getAllShopSummaries();
});

/// 历史商圈/城市列表
final distinctAreasProvider = FutureProvider<List<String>>((ref) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getDistinctAreas();
});

/// 首页筛选后的点评列表
final reviewsProvider = FutureProvider<List<ReviewModel>>((ref) async {
  ref.watch(dataRevisionProvider);
  final filter = ref.watch(reviewFilterProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getReviews(filter: filter);
});

/// 全部已发布点评（供消费账单等全局统计使用，不受首页筛选影响）
final publishedReviewsProvider = FutureProvider<List<ReviewModel>>((ref) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getReviews();
});

/// 草稿箱列表（仅按关键词搜索）
final draftsProvider =
    FutureProvider.family<List<ReviewModel>, String>((ref, query) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getDrafts(query: query);
});

/// 草稿数量
final draftCountProvider = FutureProvider<int>((ref) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getDraftCount();
});

/// 心愿单列表
typedef WishlistQuery = ({bool completed, WishlistType? type, String query});

final wishlistItemsProvider =
    FutureProvider.family<List<WishlistItemModel>, WishlistQuery>(
        (ref, params) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getWishlistItems(
    completed: params.completed,
    type: params.type,
    query: params.query,
  );
});

/// 心愿单待实现 / 已实现数量
final wishlistCountsProvider =
    FutureProvider<({int pending, int completed})>((ref) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getWishlistCounts();
});

/// 单条点评详情
final reviewDetailProvider =
    FutureProvider.family<ReviewModel?, String>((ref, reviewId) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getReviewById(reviewId);
});

/// 店铺详情
final shopDetailProvider =
    FutureProvider.family<ShopModel?, String>((ref, shopId) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getShopById(shopId);
});

/// 店铺下的全部点评
final shopReviewsProvider =
    FutureProvider.family<List<ReviewModel>, String>((ref, shopId) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getReviews(shopId: shopId);
});

/// 个人统计洞察
final reviewStatsProvider = FutureProvider<ReviewStats>((ref) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(reviewRepositoryProvider);
  return repo.getStats();
});

/// 本地图片占用空间
final storageBytesProvider = FutureProvider<int>((ref) async {
  ref.watch(dataRevisionProvider);
  final media = ref.watch(mediaStorageProvider);
  return media.calculateStorageBytes();
});

/// 便于启动阶段一次性初始化数据库与配置
Future<({Database db, SharedPreferences prefs})> initLocalDependencies() async {
  final db = await AppDatabase.instance;
  final prefs = await SharedPreferences.getInstance();
  return (db: db, prefs: prefs);
}
