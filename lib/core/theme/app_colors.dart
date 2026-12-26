import 'package:material_ui/material_ui.dart';

/// 温柔清爽风配色系统
class AppColors {
  AppColors._();

  // 背景与卡片层级
  static const Color background = Color(0xFFFAFBF8); // 暖米白画布
  static const Color surface = Color(0xFFFFFFFF); // 纯白卡片
  static const Color surfaceSoft = Color(0xFFF3F6F3); // 轻薄荷灰底块
  static const Color border = Color(0xFFE6EDE8); // 细腻边框

  // 主色：鼠尾草薄荷绿
  static const Color primary = Color(0xFF68A388);
  static const Color primaryDark = Color(0xFF4B8269);
  static const Color primarySoft = Color(0xFFE7F3EC);

  // 文字层级
  static const Color textPrimary = Color(0xFF2B3832);
  static const Color textSecondary = Color(0xFF66756D);
  static const Color textHint = Color(0xFF9AA8A0);

  // 语义色彩（赞美 / 吐槽 / 评分 / 信息）
  static const Color praiseBg = Color(0xFFEAF5EE);
  static const Color praiseFg = Color(0xFF3A6F55);

  static const Color complaintBg = Color(0xFFFCEFEF);
  static const Color complaintFg = Color(0xFFB55B5B);

  static const Color star = Color(0xFFEEAA64);
  static const Color starBg = Color(0xFFFFF5E8);

  static const Color infoBg = Color(0xFFEEF4F8);
  static const Color infoFg = Color(0xFF527D99);

  static const Color neutralBg = Color(0xFFF1F3F1);
  static const Color neutralFg = Color(0xFF6A7770);

  // 分类温柔莫兰迪预设色板
  static const List<Color> categoryPalette = [
    Color(0xFF68A388), // 鼠尾草绿
    Color(0xFFE59B78), // 暖杏橘
    Color(0xFF7CA7C4), // 雾霾蓝
    Color(0xFFC88FA6), // 柔玫瑰粉
    Color(0xFF9C8FC4), // 淡薰衣草
    Color(0xFF7BB3A8), // 清薄荷青
    Color(0xFFD6AE6B), // 焦糖奶黄
    Color(0xFF8EA87B), // 抹茶嫩绿
  ];
}

/// 分类可选图标目录
class CategoryIconCatalog {
  CategoryIconCatalog._();

  static const Map<String, IconData> icons = {
    'restaurant': Icons.restaurant_rounded,
    'takeout_dining': Icons.takeout_dining_rounded,
    'local_cafe': Icons.local_cafe_rounded,
    'icecream': Icons.icecream_rounded,
    'shopping_bag': Icons.shopping_bag_rounded,
    'checkroom': Icons.checkroom_rounded,
    'park': Icons.park_rounded,
    'bakery': Icons.bakery_dining_rounded,
    'ramen': Icons.ramen_dining_rounded,
    'spa': Icons.spa_rounded,
    'movie': Icons.movie_filter_rounded,
    'menu_book': Icons.menu_book_rounded,
    'hotel': Icons.bed_rounded,
    'pets': Icons.pets_rounded,
    'flight': Icons.luggage_rounded,
    'landscape': Icons.landscape_rounded,
    'wallet': Icons.account_balance_wallet_rounded,
    'gift': Icons.card_giftcard_rounded,
    'home': Icons.chair_rounded,
    'star': Icons.auto_awesome_rounded,
  };

  static IconData resolve(String key) {
    return icons[key] ?? Icons.auto_awesome_rounded;
  }
}
