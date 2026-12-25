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
/// - 即时弹出不排队，最多紧凑折叠展示 3 层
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
          top: MediaQuery.paddingOf(context).top + 56,
          left: 24,
          right: 24,
          child: ValueListenableBuilder<List<_ToastEntry>>(
            valueListenable: GentleToast._entries,
            builder: (context, items, _) {
              if (items.isEmpty) return const SizedBox.shrink();

              final stackHeight = 56.0 + (items.length - 1) * 10.0;
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: SizedBox(
                    width: double.infinity,
                    height: stackHeight,
                    child: Stack(
                      alignment: Alignment.topCenter,
                      clipBehavior: Clip.none,
                      children: [
                        // 反向渲染：最旧的在最底，最新（index 0）绘制在最前方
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
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _StackedToastCard extends StatefulWidget {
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
  State<_StackedToastCard> createState() => _StackedToastCardState();
}

class _StackedToastCardState extends State<_StackedToastCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enterCtrl;
  late final Animation<double> _enterFade;
  late final Animation<double> _enterSlideY;
  late final Animation<double> _enterScale;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    final curved = CurvedAnimation(
      parent: _enterCtrl,
      curve: Curves.easeOutCubic,
    );
    _enterFade = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _enterSlideY = Tween<double>(begin: -26.0, end: 0.0).animate(curved);
    _enterScale = Tween<double>(begin: 0.93, end: 1.0).animate(curved);
    _enterCtrl.forward();
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final depth = widget.depth;
    final isFront = depth == 0;
    final topOffset = depth == 0
        ? 0.0
        : (depth == 1 ? 10.0 : 19.0);
    final depthScale = depth == 0
        ? 1.0
        : (depth == 1 ? 0.94 : 0.88);
    final depthOpacity = depth == 0
        ? 1.0
        : (depth == 1 ? 0.82 : 0.56);
    final cardColor = depth == 0
        ? AppColors.surface
        : (depth == 1 ? const Color(0xFFF3F7F4) : const Color(0xFFEAF0EC));

    final (icon, accentColor, softBg) = switch (widget.entry.type) {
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
      duration: const Duration(milliseconds: 230),
      curve: Curves.easeOutCubic,
      top: topOffset,
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: !isFront,
        child: AnimatedBuilder(
          animation: _enterCtrl,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, _enterSlideY.value),
              child: Opacity(
                opacity: _enterFade.value,
                child: Transform.scale(
                  scale: _enterScale.value,
                  alignment: Alignment.topCenter,
                  child: child,
                ),
              ),
            );
          },
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: depthOpacity,
            child: AnimatedScale(
              duration: const Duration(milliseconds: 230),
              curve: Curves.easeOutCubic,
              scale: depthScale,
              alignment: Alignment.topCenter,
              child: GestureDetector(
                onTap: isFront ? widget.onDismiss : null,
                onVerticalDragEnd: isFront
                    ? (details) {
                        if ((details.primaryVelocity ?? 0) < -80) {
                          widget.onDismiss();
                        }
                      }
                    : null,
                child: Material(
                  color: Colors.transparent,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 46),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isFront
                            ? accentColor.withValues(alpha: 0.32)
                            : AppColors.border,
                        width: isFront ? 1.2 : 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2B3832)
                              .withValues(alpha: isFront ? 0.13 : 0.05),
                          blurRadius: isFront ? 18 : 8,
                          offset: Offset(0, isFront ? 6 : 2),
                        ),
                      ],
                    ),
                    child: Row(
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
                        Expanded(
                          child: Text(
                            widget.entry.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight:
                                  isFront ? FontWeight.w600 : FontWeight.w500,
                              color: isFront
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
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
