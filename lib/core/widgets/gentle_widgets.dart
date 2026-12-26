import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/review_model.dart';
import '../../providers/app_providers.dart';
import '../theme/app_colors.dart';
import '../utils/media_storage_service.dart';

/// 温柔风格圆角卡片容器
class GentleSectionCard extends StatelessWidget {
  const GentleSectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = AppColors.surface,
    this.borderColor = AppColors.border,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A2B3832),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: borderColor, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

/// 态度结论软胶囊标签
class VerdictBadge extends StatelessWidget {
  const VerdictBadge({
    super.key,
    required this.verdict,
    this.compact = false,
  });

  final ReviewVerdict verdict;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: verdict.bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            verdict.icon,
            size: compact ? 12 : 14,
            color: verdict.fgColor,
          ),
          const SizedBox(width: 4),
          Text(
            compact ? verdict.shortLabel : verdict.label,
            style: TextStyle(
              color: verdict.fgColor,
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// 展示型星级评分条（支持 0.5 星）
class StarRatingDisplay extends StatelessWidget {
  const StarRatingDisplay({
    super.key,
    required this.rating,
    this.size = 15,
    this.showNumber = true,
  });

  final double rating;
  final double size;
  final bool showNumber;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...List.generate(5, (index) {
          final starValue = index + 1;
          IconData icon;
          if (rating >= starValue) {
            icon = Icons.star_rounded;
          } else if (rating >= starValue - 0.5) {
            icon = Icons.star_half_rounded;
          } else {
            icon = Icons.star_outline_rounded;
          }
          return Icon(
            icon,
            size: size,
            color: AppColors.star,
          );
        }),
        if (showNumber) ...[
          const SizedBox(width: 4),
          Text(
            rating.toStringAsFixed(1),
            style: TextStyle(
              fontSize: size * 0.85,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ],
    );
  }
}

/// 交互式 0.5 分精细打分条（支持 0 ~ 5 分，带轻震动反馈）
class HalfStarRatingPicker extends StatelessWidget {
  const HalfStarRatingPicker({
    super.key,
    required this.rating,
    required this.onChanged,
    this.starSize = 34,
  });

  final double rating;
  final ValueChanged<double> onChanged;
  final double starSize;

  void _emit(double next) {
    if (next != rating) {
      HapticFeedback.selectionClick();
      onChanged(next);
    }
  }

  void _updateFromLocalX(
    double dx,
    double totalWidth, {
    required bool isTap,
  }) {
    if (dx <= 6) {
      _emit(0.0);
      return;
    }
    final ratio = (dx / totalWidth).clamp(0.0, 1.0);
    final raw = ((ratio * 10).ceil() / 2.0).clamp(0.5, 5.0);
    if (isTap && raw == 0.5 && rating == 0.5) {
      _emit(0.0);
      return;
    }
    _emit(raw);
  }

  @override
  Widget build(BuildContext context) {
    final totalWidth = starSize * 5 + 16;
    final isZero = rating <= 0;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 8,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => _updateFromLocalX(
            details.localPosition.dx,
            totalWidth,
            isTap: true,
          ),
          onHorizontalDragUpdate: (details) => _updateFromLocalX(
            details.localPosition.dx,
            totalWidth,
            isTap: false,
          ),
          child: SizedBox(
            width: totalWidth,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(5, (index) {
                final starIndex = index + 1;
                IconData icon;
                if (rating >= starIndex) {
                  icon = Icons.star_rounded;
                } else if (rating >= starIndex - 0.5) {
                  icon = Icons.star_half_rounded;
                } else {
                  icon = Icons.star_outline_rounded;
                }
                return Icon(
                  icon,
                  size: starSize,
                  color: AppColors.star,
                );
              }),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isZero ? AppColors.surfaceSoft : AppColors.starBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '${rating.toStringAsFixed(1)} 分',
            style: TextStyle(
              color: isZero ? AppColors.textSecondary : const Color(0xFFB5722B),
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (!isZero)
          InkWell(
            onTap: () => _emit(0.0),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surfaceSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: const Text(
                '0分',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 本地相对路径图片/视频封面展示组件（视频自动展示首帧封面并叠加播放角标）
class LocalReviewImage extends ConsumerWidget {
  const LocalReviewImage({
    super.key,
    required this.relativePath,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius = BorderRadius.zero,
    this.showVideoBadge = true,
  });

  final String relativePath;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final bool showVideoBadge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storage = ref.watch(mediaStorageProvider);
    final isVideo = MediaStorageService.isVideoPath(relativePath);
    final displayPath = isVideo
        ? MediaStorageService.videoThumbnailRelativePath(relativePath)
        : relativePath;

    final syncFile = storage.resolveFileSync(displayPath);
    if (syncFile != null) {
      if (syncFile.existsSync()) {
        return _wrapWithVideoBadge(_buildFile(syncFile), isVideo);
      }
      if (!isVideo) {
        return _placeholder();
      }
      final syncVideoFile = storage.resolveFileSync(relativePath);
      if (syncVideoFile != null && !syncVideoFile.existsSync()) {
        return _wrapWithVideoBadge(_videoPlaceholder(), true);
      }
    }

    if (isVideo) {
      return FutureBuilder<File?>(
        future: storage.ensureVideoThumbnail(relativePath),
        builder: (context, snapshot) {
          final thumbFile = snapshot.data;
          final base = (thumbFile != null && thumbFile.existsSync())
              ? _buildFile(thumbFile)
              : _videoPlaceholder();
          return _wrapWithVideoBadge(base, true);
        },
      );
    }

    return FutureBuilder<File>(
      future: storage.resolveFile(displayPath),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file == null) return _placeholder();
        return _buildFile(file);
      },
    );
  }

  Widget _wrapWithVideoBadge(Widget child, bool isVideo) {
    if (!isVideo || !showVideoBadge) return child;
    final compact = (width != null && width! <= 105) ||
        (height != null && height! <= 105);
    final circleSize = compact ? 24.0 : 36.0;
    final iconSize = compact ? 15.0 : 21.0;

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.passthrough,
        alignment: Alignment.center,
        children: [
          child,
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Container(
                  width: circleSize,
                  height: circleSize,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.46),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                      width: compact ? 1.1 : 1.4,
                    ),
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: iconSize,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFile(File file) {
    if (!file.existsSync()) return _placeholder();
    return ClipRRect(
      borderRadius: borderRadius,
      child: Image.file(
        file,
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _placeholder(),
      ),
    );
  }

  Widget _videoPlaceholder() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF232B27),
        borderRadius: borderRadius,
      ),
      alignment: Alignment.center,
      child: showVideoBadge
          ? const SizedBox.shrink()
          : const Icon(
              Icons.videocam_rounded,
              color: Colors.white70,
              size: 28,
            ),
    );
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: borderRadius,
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.photo_outlined,
        color: AppColors.textHint,
        size: 28,
      ),
    );
  }
}

/// 温柔空状态组件
class GentleEmptyState extends StatelessWidget {
  const GentleEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Icon(icon, size: 36, color: AppColors.primaryDark),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
