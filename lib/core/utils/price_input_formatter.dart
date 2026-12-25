import 'package:flutter/services.dart';

/// 温柔金额输入限制器：
/// - 最多输入 [maxDigits] 个数字（不含小数点，默认 7 位）
/// - 小数点后最多 [maxDecimals] 位（默认 2 位）
/// - 任何不符合金额格式的输入直接拒绝并保留原值，绝不主动清空输入框
class PriceInputFormatter extends TextInputFormatter {
  const PriceInputFormatter({
    this.maxDigits = 7,
    this.maxDecimals = 2,
  });

  final int maxDigits;
  final int maxDecimals;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) {
      return newValue;
    }

    // 如果用户正在对历史超长数值做删除操作，允许正常退格
    if (text.length < oldValue.text.length &&
        RegExp(r'^[\d.]*$').hasMatch(text)) {
      return newValue;
    }

    // 仅允许「整数」或「整数.小数」，禁止负号、空格、字母、多个小数点、以小数点开头
    if (!RegExp(r'^\d+(\.\d*)?$').hasMatch(text)) {
      return oldValue;
    }

    // 禁止无意义的前导连续零（如 00、01），保留 0 和 0.xx
    if (text.length >= 2 && text.startsWith('0') && text[1] != '.') {
      return oldValue;
    }

    // 统计总数字个数（不含小数点）不超过 maxDigits
    final digitCount = text.replaceAll('.', '').length;
    if (digitCount > maxDigits) {
      return oldValue;
    }

    // 校验小数点后最多 maxDecimals 位
    final dotIndex = text.indexOf('.');
    if (dotIndex != -1) {
      final fraction = text.substring(dotIndex + 1);
      if (fraction.length > maxDecimals) {
        return oldValue;
      }
    }

    return newValue;
  }
}
