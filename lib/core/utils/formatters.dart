import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static String formatPrice(double? price) {
    if (price == null) return '';
    if (price == price.roundToDouble()) {
      return '¥${price.toInt()}';
    }
    return '¥${price.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '')}';
  }

  static String formatRating(double rating) {
    return rating.toStringAsFixed(1);
  }

  static String formatDate(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    return DateFormat('yyyy.MM.dd').format(dt);
  }

  static String formatMonthDay(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final now = DateTime.now();
    if (dt.year == now.year) {
      return DateFormat('M月d日').format(dt);
    }
    return DateFormat('yyyy年M月d日').format(dt);
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}
