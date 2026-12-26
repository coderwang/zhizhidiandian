import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/gentle_overlays.dart';
import '../../core/widgets/gentle_toast.dart';
import '../../core/widgets/gentle_widgets.dart';
import '../../providers/app_providers.dart';
import '../categories/categories_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _exporting = false;
  bool _importing = false;
  bool _cleaning = false;

  Future<void> _exportBackup() async {
    setState(() => _exporting = true);
    try {
      final zipFile =
          await ref.read(backupServiceProvider).createBackupZip();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(zipFile.path)],
          text: '指指点点本地完整备份包（包含全部点评与图片）',
        ),
      );
      if (mounted) {
        GentleToast.success(context, '备份包已生成，可保存到网盘或发给新手机');
      }
    } catch (e) {
      if (mounted) {
        GentleToast.error(context, '导出备份失败：$e');
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _importBackup() async {
    final confirmed = await showGentleDialog<bool>(
      context: context,
      icon: Icons.restore_rounded,
      iconBgColor: AppColors.primarySoft,
      iconColor: AppColors.primaryDark,
      title: '从 ZIP 备份包还原？',
      message: '导入备份将会用备份包中的记录覆盖当前本地数据。建议先导出当前数据做一份备份再继续。',
      actions: const [
        GentleDialogAction(label: '取消', value: false),
        GentleDialogAction(label: '选择备份文件', value: true, isPrimary: true),
      ],
    );
    if (confirmed != true) return;

    setState(() => _importing = true);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: '选择指指点点 ZIP 备份包',
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );
      if (picked == null || picked.path == null) return;

      final result = await ref
          .read(backupServiceProvider)
          .importBackupZip(File(picked.path!));
      ref.read(dataRevisionProvider.notifier).bump();

      if (mounted) {
        GentleToast.success(
          context,
          '恢复成功：${result.categoriesCount} 个分类、${result.reviewsCount} 条点评、${result.wishlistCount} 条心愿、${result.imagesCount} 个媒体文件',
        );
      }
    } catch (e) {
      if (mounted) {
        GentleToast.error(context, '恢复备份失败：$e');
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _cleanOrphanImages() async {
    setState(() => _cleaning = true);
    try {
      final refs =
          await ref.read(reviewRepositoryProvider).getAllReferencedImagePaths();
      final removed =
          await ref.read(mediaStorageProvider).cleanOrphanImages(refs);
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) {
        GentleToast.success(
          context,
          removed == 0 ? '本地媒体库很整洁，没有残留文件' : '已清理 $removed 个未引用的残留文件',
        );
      }
    } finally {
      if (mounted) setState(() => _cleaning = false);
    }
  }

  Future<void> _togglePrivacyLock(bool nextValue) async {
    if (!nextValue) {
      await ref.read(privacyLockProvider.notifier).setEnabled(false);
      if (mounted) {
        GentleToast.show(context, '已关闭隐私应用锁');
      }
      return;
    }

    final auth = LocalAuthentication();
    try {
      final supported = await auth.isDeviceSupported();
      if (!supported) {
        if (mounted) {
          GentleToast.warning(context, '当前设备不支持生物识别或系统锁屏验证');
        }
        return;
      }
      final verified = await auth.authenticate(
        localizedReason: '验证身份以开启「指指点点」隐私应用锁',
        persistAcrossBackgrounding: true,
      );
      if (verified) {
        await ref.read(privacyLockProvider.notifier).setEnabled(true);
        if (mounted) {
          GentleToast.success(context, '隐私应用锁已开启');
        }
      }
    } catch (e) {
      if (mounted) {
        GentleToast.error(context, '无法启用隐私锁：$e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final storageBytesAsync = ref.watch(storageBytesProvider);
    final privacyLocked = ref.watch(privacyLockProvider);
    final stats = ref.watch(reviewStatsProvider).asData?.value;
    final wishCounts = ref.watch(wishlistCountsProvider).asData?.value;
    final totalWishes =
        (wishCounts?.pending ?? 0) + (wishCounts?.completed ?? 0);

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('设置与备份'),
            Text(
              '纯本地存储 · 数据完全掌握在你手里',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          // 分类自定义
          GentleSectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: ListTile(
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.dashboard_customize_outlined,
                  color: AppColors.primaryDark,
                ),
              ),
              title: const Text(
                '分类与子维度管理',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              subtitle: const Text(
                '新建分类、挑选温柔主题色、配置专属分项评分',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CategoriesScreen(),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 14),

          // 数据备份与换机迁移
          GentleSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.archive_outlined,
                      size: 19,
                      color: AppColors.primaryDark,
                    ),
                    SizedBox(width: 8),
                    Text(
                      '数据备份与换机迁移',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  '作为纯本地应用，建议定期导出 ZIP 完整备份包（含全部点评、心愿单、店铺、追评与本地图片），换手机时一键导入还原。',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 46),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        onPressed: _exporting ? null : _exportBackup,
                        icon: _exporting
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.upload_file_rounded, size: 18),
                        label: Text(
                          _exporting ? '打包中...' : '导出备份',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 46),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        onPressed: _importing ? null : _importBackup,
                        icon: _importing
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.download_rounded, size: 18),
                        label: Text(
                          _importing ? '恢复中...' : '导入还原',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 本地图片存储管理
          GentleSectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Column(
              children: [
                ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.starBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.photo_library_outlined,
                      color: Color(0xFFB5722B),
                    ),
                  ),
                  title: const Text(
                    '本地图片空间',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  subtitle: Text(
                    storageBytesAsync.when(
                      data: (bytes) => '当前占用 ${AppFormatters.formatBytes(bytes)}',
                      loading: () => '正在计算占用空间...',
                      error: (_, _) => '计算失败',
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  trailing: TextButton(
                    onPressed: _cleaning ? null : _cleanOrphanImages,
                    child: Text(_cleaning ? '清理中...' : '清理残留'),
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
                SwitchListTile(
                  secondary: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.infoBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.infoFg,
                    ),
                  ),
                  title: const Text(
                    '隐私应用锁',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  subtitle: const Text(
                    '打开 App 时使用 FaceID / 指纹 / 系统密码解锁',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  value: privacyLocked,
                  onChanged: _togglePrivacyLock,
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 纯本地隐私承诺卡
          GentleSectionCard(
            color: AppColors.surfaceSoft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '关于「指指点点」',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '• 100% 纯本地离线运行，无需注册账号，不上传任何个人点评与照片。\n'
                  '• 零第三方地图接口费用，随时随地安心记下最真实的夸夸与吐槽。\n'
                  '• 当前已珍藏 ${stats?.totalPublished ?? 0} 条点评、${stats?.draftCount ?? 0} 篇草稿与 $totalWishes 条心愿。',
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.65,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
