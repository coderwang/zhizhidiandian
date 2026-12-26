import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../../data/models/category_model.dart';

class AppDatabase {
  AppDatabase._();

  static const String dbFileName = 'zhizhidiandian.db';
  static const int dbVersion = 3;

  static Database? _instance;

  static Future<Database> get instance async {
    if (_instance != null && _instance!.isOpen) {
      return _instance!;
    }
    final dbDir = await getDatabasesPath();
    final path = p.join(dbDir, dbFileName);
    _instance = await openAtPath(path);
    return _instance!;
  }

  /// 支持在测试环境传入自定义路径或 inMemoryDatabasePath
  static Future<Database> openAtPath(
    String path, {
    DatabaseFactory? factory,
    bool seedDefaults = true,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    return dbFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: dbVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createTables(db);
          if (seedDefaults) {
            await _seedDefaultCategories(db);
          }
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              'ALTER TABLE reviews ADD COLUMN source_review_id TEXT',
            );
            await db.execute(
              'CREATE INDEX IF NOT EXISTS idx_reviews_source ON reviews(source_review_id)',
            );
          }
          if (oldVersion < 3) {
            await _createWishlistTable(db);
          }
        },
      ),
    );
  }

  static Future<void> _createWishlistTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS wishlist_items (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL DEFAULT 'place',
        title TEXT NOT NULL,
        category_id TEXT,
        priority TEXT NOT NULL DEFAULT 'normal',
        shop_or_brand TEXT NOT NULL DEFAULT '',
        area TEXT NOT NULL DEFAULT '',
        location_or_channel TEXT NOT NULL DEFAULT '',
        budget REAL,
        note TEXT NOT NULL DEFAULT '',
        images_json TEXT NOT NULL DEFAULT '[]',
        is_completed INTEGER NOT NULL DEFAULT 0,
        completed_at INTEGER,
        linked_review_id TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_wishlist_completed ON wishlist_items(is_completed, updated_at DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_wishlist_type ON wishlist_items(type)',
    );
  }

  static Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        icon_key TEXT NOT NULL,
        color_value INTEGER NOT NULL,
        sub_dimensions_json TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE shops (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        area TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        note TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE reviews (
        id TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        shop_id TEXT NOT NULL,
        product_name TEXT NOT NULL,
        price REAL,
        rating REAL NOT NULL,
        verdict TEXT NOT NULL,
        praises_json TEXT NOT NULL DEFAULT '[]',
        complaints_json TEXT NOT NULL DEFAULT '[]',
        sub_scores_json TEXT NOT NULL DEFAULT '{}',
        note TEXT NOT NULL DEFAULT '',
        is_draft INTEGER NOT NULL DEFAULT 0,
        source_review_id TEXT,
        visited_at INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE RESTRICT,
        FOREIGN KEY (shop_id) REFERENCES shops(id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE review_images (
        id TEXT PRIMARY KEY,
        review_id TEXT NOT NULL,
        relative_path TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (review_id) REFERENCES reviews(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE review_followups (
        id TEXT PRIMARY KEY,
        review_id TEXT NOT NULL,
        content TEXT NOT NULL,
        rating REAL,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (review_id) REFERENCES reviews(id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_reviews_category ON reviews(category_id)',
    );
    await db.execute(
      'CREATE INDEX idx_reviews_shop ON reviews(shop_id)',
    );
    await db.execute(
      'CREATE INDEX idx_reviews_visited ON reviews(visited_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_reviews_source ON reviews(source_review_id)',
    );
    await db.execute(
      'CREATE INDEX idx_review_images_review ON review_images(review_id)',
    );
    await db.execute(
      'CREATE INDEX idx_review_followups_review ON review_followups(review_id)',
    );

    await _createWishlistTable(db);
  }

  static Future<void> _seedDefaultCategories(Database db) async {
    final batch = db.batch();
    for (final cat in CategoryModel.defaults()) {
      batch.insert(
        'categories',
        cat.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  static Future<void> close() async {
    if (_instance != null && _instance!.isOpen) {
      await _instance!.close();
    }
    _instance = null;
  }
}
