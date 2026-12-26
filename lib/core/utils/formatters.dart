import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static String _formatRawNumber(double price) {
    if (price == price.roundToDouble()) {
      return price.toInt().toString();
    }
    return price.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static String formatPrice(double? price) {
    if (price == null) return '';
    return '¥${_formatRawNumber(price)}';
  }

  /// 列表页价格展示：数字部分最多展示 [maxDigits] 位，超出打点省略
  static String formatListPrice(double? price, {int maxDigits = 5}) {
    if (price == null) return '';
    final raw = _formatRawNumber(price);
    final digitCount = raw.replaceAll('.', '').length;
    if (digitCount <= maxDigits) {
      return '¥$raw';
    }
    final buf = StringBuffer('¥');
    int digitsSeen = 0;
    for (var i = 0; i < raw.length; i++) {
      final ch = raw[i];
      if (ch == '.') {
        if (digitsSeen < maxDigits) {
          buf.write(ch);
        }
      } else {
        if (digitsSeen >= maxDigits) break;
        buf.write(ch);
        digitsSeen++;
      }
    }
    var result = buf.toString();
    if (result.endsWith('.')) {
      result = result.substring(0, result.length - 1);
    }
    return '$result...';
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

  static String formatMonthDayTime(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final now = DateTime.now();
    if (dt.year == now.year) {
      return DateFormat('M月d日 HH:mm').format(dt);
    }
    return DateFormat('yyyy年M月d日 HH:mm').format(dt);
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}
