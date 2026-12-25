import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';

enum GentleToastType {
  info,
  success,
  warning,
  error,
}

class _ToastEntry {
  _ToastEntry({
    required this.id,
    required this.message,
    required this.type,
    required this.timer,
  });

  final int id;
  final String message;
  final GentleToastType type;
  final Timer timer;
}

/// 顶层折叠堆叠式 Toast 管理器：
/// - 挂载在应用根层级，永不被底部弹窗、对话框或底部导航栏遮挡
/// - 即时触发不排队，最多紧凑折叠展示 3 层
/// - 超过 3 层时最早那层立即消失
class GentleToast {
  GentleToast._();

  static const int maxStack = 3;
  static int _seq = 0;
  static final ValueNotifier<List<_ToastEntry>> _entries =
      ValueNotifier<List<_ToastEntry>>(const []);

  static void show(
    BuildContext context,
    String message, {
    GentleToastType type = GentleToastType.info,
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;

    final id = ++_seq;
    final current = List<_ToastEntry>.from(_entries.value);

    // 超过最大叠层时，立即移除最早的一条并取消其定时器
    while (current.length >= maxStack) {
      final oldest = current.removeLast();
      oldest.timer.cancel();
    }

    final timer = Timer(duration, () => dismiss(id));
    // 最新的一条放在索引 0（最前方）
    current.insert(
      0,
      _ToastEntry(
        id: id,
        message: trimmed,
        type: type,
        timer: timer,
      ),
    );
    _entries.value = current;
  }

  static void success(BuildContext context, String message) {
    show(context, message, type: GentleToastType.success);
  }

  static void warning(BuildContext context, String message) {
    show(context, message, type: GentleToastType.warning);
  }

  static void error(BuildContext context, String message) {
    show(context, message, type: GentleToastType.error);
  }

  static void dismiss(int id) {
    final current = List<_ToastEntry>.from(_entries.value);
    final idx = current.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    current[idx].timer.cancel();
    current.removeAt(idx);
    _entries.value = current;
  }

  static void clearAll() {
    for (final e in _entries.value) {
      e.timer.cancel();
    }
    _entries.value = const [];
  }
}

/// 挂载在 MaterialApp.builder 顶层的 Toast 渲染宿主
class GentleToastHost extends StatelessWidget {
  const GentleToastHost({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned(
          top: MediaQuery.paddingOf(context).top + 10,
          left: 16,
          right: 16,
          child: ValueListenableBuilder<List<_ToastEntry>>(
            valueListenable: GentleToast._entries,
            builder: (context, items, _) {
              if (items.isEmpty) return const SizedBox.shrink();

              // 反向渲染：最底层先绘制，索引 0（最新）最后绘制覆盖在最前面
              final stackHeight = 52.0 + (items.length - 1) * 10.0;
              return IgnorePointer(
                ignoring: false,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  height: stackHeight,
                  child: Stack(
                    alignment: Alignment.topCenter,
                    clipBehavior: Clip.none,
                    children: [
                      for (var i = items.length - 1; i >= 0; i--)
                        _StackedToastCard(
                          key: ValueKey(items[i].id),
                          entry: items[i],
                          depth: i,
                          onDismiss: () => GentleToast.dismiss(items[i].id),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _StackedToastCard extends StatelessWidget {
  const _StackedToastCard({
    super.key,
    required this.entry,
    required this.depth,
    required this.onDismiss,
  });

  final _ToastEntry entry;
  final int depth;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final topOffset = depth * 9.0;
    final scale = (1.0 - depth * 0.045).clamp(0.85, 1.0);
    final opacity = (1.0 - depth * 0.16).clamp(0.55, 1.0);

    final (icon, accentColor, softBg) = switch (entry.type) {
      GentleToastType.success => (
          Icons.check_circle_rounded,
          AppColors.praiseFg,
          AppColors.praiseBg,
        ),
      GentleToastType.warning => (
          Icons.info_rounded,
          const Color(0xFFB5722B),
          AppColors.starBg,
        ),
      GentleToastType.error => (
          Icons.error_rounded,
          AppColors.complaintFg,
          AppColors.complaintBg,
        ),
      GentleToastType.info => (
          Icons.spa_rounded,
          AppColors.primaryDark,
          AppColors.primarySoft,
        ),
    };

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      top: topOffset,
      left: 0,
      right: 0,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: opacity,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          scale: scale,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: depth == 0 ? onDismiss : null,
            onVerticalDragEnd: depth == 0
                ? (details) {
                    if ((details.primaryVelocity ?? 0) < -80) {
                      onDismiss();
                    }
                  }
                : null,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: depth == 0
                            ? accentColor.withValues(alpha: 0.25)
                            : AppColors.border,
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2B3832)
                              .withValues(alpha: depth == 0 ? 0.12 : 0.06),
                          blurRadius: depth == 0 ? 18 : 10,
                          offset: Offset(0, depth == 0 ? 6 : 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: softBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(icon, size: 15, color: accentColor),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            entry.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
