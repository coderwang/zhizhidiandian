import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../utils/media_storage_service.dart';
import 'gentle_toast.dart';
import 'gentle_widgets.dart';

/// 底部添加媒体弹窗的可选动作
enum MediaPickAction {
  photos,
  video,
  camera,
}

/// 弹出温柔风格底部选择框：照片 / 视频 / 拍照
Future<MediaPickAction?> showMediaSourceSheet(
  BuildContext context, {
  required int remainingSlots,
}) {
  return showModalBottomSheet<MediaPickAction>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      return Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                '添加照片或视频',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '还可添加 $remainingSlots 个（照片与视频合计最多 ${MediaStorageService.maxMediaCount} 个）',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              _MediaSourceTile(
                icon: Icons.photo_library_outlined,
                accentColor: AppColors.primary,
                title: '选择照片',
                subtitle: '从系统相册选择一张或多张照片',
                onTap: () => Navigator.of(ctx).pop(MediaPickAction.photos),
              ),
              const SizedBox(height: 10),
              _MediaSourceTile(
                icon: Icons.video_library_outlined,
                accentColor: const Color(0xFF7CA7C4),
                title: '选择视频',
                subtitle: '从相册上传视频，单个最大 200MB，自动截取首帧封面',
                onTap: () => Navigator.of(ctx).pop(MediaPickAction.video),
              ),
              const SizedBox(height: 10),
              _MediaSourceTile(
                icon: Icons.camera_alt_outlined,
                accentColor: const Color(0xFFE59B78),
                title: '拍照',
                subtitle: '打开相机现场拍摄照片',
                onTap: () => Navigator.of(ctx).pop(MediaPickAction.camera),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('取消'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _MediaSourceTile extends StatelessWidget {
  const _MediaSourceTile({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceSoft,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accentColor, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textHint,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 统一执行照片/视频/拍照选取与本地落盘（含数量上限与 200MB 视频体积校验）
Future<List<String>> pickAndStoreMedia({
  required BuildContext context,
  required MediaPickAction action,
  required ImagePicker imagePicker,
  required MediaStorageService storage,
  required int remainingSlots,
}) async {
  if (remainingSlots <= 0) {
    GentleToast.warning(
      context,
      '照片与视频合计最多上传 ${MediaStorageService.maxMediaCount} 个',
    );
    return const [];
  }

  final added = <String>[];
  try {
    switch (action) {
      case MediaPickAction.photos:
        if (remainingSlots == 1) {
          final xFile = await imagePicker.pickImage(
            source: ImageSource.gallery,
            imageQuality: 90,
          );
          if (xFile != null) {
            added.add(await storage.saveCompressedImage(xFile.path));
          }
        } else {
          final picked = await imagePicker.pickMultiImage(
            imageQuality: 90,
            limit: remainingSlots,
          );
          var truncated = false;
          for (final xFile in picked) {
            if (added.length >= remainingSlots) {
              truncated = true;
              break;
            }
            added.add(await storage.saveCompressedImage(xFile.path));
          }
          if (truncated && context.mounted) {
            GentleToast.warning(
              context,
              '最多保留 ${MediaStorageService.maxMediaCount} 个照片/视频，超出部分已自动忽略',
            );
          }
        }
      case MediaPickAction.video:
        final xFile = await imagePicker.pickVideo(source: ImageSource.gallery);
        if (xFile != null) {
          final relPath = await storage.saveVideo(xFile.path);
          added.add(relPath);
        }
      case MediaPickAction.camera:
        final xFile = await imagePicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 90,
        );
        if (xFile != null) {
          added.add(await storage.saveCompressedImage(xFile.path));
        }
    }
  } on VideoTooLargeException catch (e) {
    if (context.mounted) {
      GentleToast.warning(context, e.message);
    }
  } catch (e) {
    if (context.mounted) {
      final label = action == MediaPickAction.video ? '选择视频' : '选择图片';
      GentleToast.error(context, '$label失败：$e');
    }
  }
  return added;
}

/// 编辑器通用横向媒体条：支持图片+视频混合展示、长按拖拽排序、点击大图/视频预览、统一添加入口
class ReorderableMediaStrip extends StatelessWidget {
  const ReorderableMediaStrip({
    super.key,
    required this.mediaPaths,
    required this.loading,
    required this.onAddTap,
    required this.onReorder,
    required this.onRemove,
    required this.onPreviewTap,
    this.maxCount = MediaStorageService.maxMediaCount,
    this.itemSize = 90,
  });

  final List<String> mediaPaths;
  final bool loading;
  final VoidCallback onAddTap;
  final void Function(int oldIndex, int newIndex) onReorder;
  final void Function(int index) onRemove;
  final void Function(int index) onPreviewTap;
  final int maxCount;
  final double itemSize;

  @override
  Widget build(BuildContext context) {
    final canAddMore = mediaPaths.length < maxCount;
    return SizedBox(
      height: itemSize + 4,
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        itemCount: mediaPaths.length,
        onReorderStart: (_) => HapticFeedback.mediumImpact(),
        onReorderItem: (oldIndex, newIndex) {
          onReorder(oldIndex, newIndex);
          HapticFeedback.selectionClick();
        },
        proxyDecorator: (child, index, animation) {
          return AnimatedBuilder(
            animation: animation,
            builder: (context, child) {
              final t = Curves.easeOutCubic.transform(animation.value);
              return Transform.scale(
                scale: 1.0 + 0.06 * t,
                child: Material(
                  color: Colors.transparent,
                  elevation: 6 * t,
                  borderRadius: BorderRadius.circular(14),
                  child: child,
                ),
              );
            },
            child: child,
          );
        },
        footer: canAddMore
            ? _AddMediaTile(
                size: itemSize,
                loading: loading,
                currentCount: mediaPaths.length,
                maxCount: maxCount,
                onTap: onAddTap,
              )
            : null,
        itemBuilder: (context, idx) {
          final relPath = mediaPaths[idx];
          return ReorderableDelayedDragStartListener(
            key: ValueKey(relPath),
            index: idx,
            child: Container(
              margin: const EdgeInsets.only(right: 10),
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: () => onPreviewTap(idx),
                    child: LocalReviewImage(
                      relativePath: relPath,
                      width: itemSize,
                      height: itemSize,
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  if (idx == 0)
                    Positioned(
                      bottom: 4,
                      left: 4,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            '封面',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    )
                  else if (mediaPaths.length > 1)
                    Positioned(
                      bottom: 4,
                      left: 4,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(
                            Icons.drag_indicator_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () => onRemove(idx),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AddMediaTile extends StatelessWidget {
  const _AddMediaTile({
    required this.size,
    required this.loading,
    required this.currentCount,
    required this.maxCount,
    required this.onTap,
  });

  final double size;
  final bool loading;
  final int currentCount;
  final int maxCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: loading
            ? const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.primary,
                  ),
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 24,
                    color: AppColors.primaryDark,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '照片/视频',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (currentCount > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      '$currentCount/$maxCount',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textHint,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
