import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../data/repositories/review_repository.dart';
import 'media_storage_service.dart';

class BackupImportResult {
  const BackupImportResult({
    required this.categoriesCount,
    required this.shopsCount,
    required this.reviewsCount,
    required this.wishlistCount,
    required this.imagesCount,
  });

  final int categoriesCount;
  final int shopsCount;
  final int reviewsCount;
  final int wishlistCount;
  final int imagesCount;
}

class BackupService {
  BackupService({
    required this.repository,
    required this.mediaStorage,
  });

  final ReviewRepository repository;
  final MediaStorageService mediaStorage;

  static const String manifestFileName = 'backup.json';

  /// 将全部点评、心愿单数据与本地图片打包成 ZIP 文件（默认写入系统临时目录避免永久占用空间）
  Future<File> createBackupZip({Directory? outputDir}) async {
    final snapshot = await repository.exportSnapshot();
    final jsonBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(snapshot));

    final archive = Archive()
      ..addFile(ArchiveFile(manifestFileName, jsonBytes.length, jsonBytes));

    final referencedPaths = await repository.getAllReferencedImagePaths();
    for (final relPath in referencedPaths) {
      final file = await mediaStorage.resolveFile(relPath);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        archive.addFile(ArchiveFile(relPath, bytes.length, bytes));
      }
      if (MediaStorageService.isVideoPath(relPath)) {
        final thumbRel = MediaStorageService.videoThumbnailRelativePath(relPath);
        final thumbFile = await mediaStorage.resolveFile(thumbRel);
        if (await thumbFile.exists()) {
          final thumbBytes = await thumbFile.readAsBytes();
          archive.addFile(
            ArchiveFile(thumbRel, thumbBytes.length, thumbBytes),
          );
        }
      }
    }

    final zipData = ZipEncoder().encode(archive);
    final dir = outputDir ?? await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final outFile = File(p.join(dir.path, 'zhizhidiandian_backup_$stamp.zip'));
    await outFile.writeAsBytes(zipData, flush: true);
    return outFile;
  }

  /// 从 ZIP 备份包完整还原数据库与本地媒体文件
  Future<BackupImportResult> importBackupZip(File zipFile) async {
    final bytes = await zipFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    ArchiveFile? manifestEntry;
    for (final entry in archive.files) {
      if (entry.isFile && entry.name == manifestFileName) {
        manifestEntry = entry;
        break;
      }
    }
    if (manifestEntry == null) {
      throw const FormatException('备份文件无效：未找到 backup.json');
    }

    final manifestStr = utf8.decode(manifestEntry.content as List<int>);
    final Map<String, dynamic> snapshot =
        jsonDecode(manifestStr) as Map<String, dynamic>;

    if (!snapshot.containsKey('categories') || !snapshot.containsKey('reviews')) {
      throw const FormatException('备份文件格式不完整，无法恢复');
    }

    // 先恢复媒体文件（含图片、视频及首帧封面）到本地目录
    final rootDir = await mediaStorage.getRootDir();
    int restoredImages = 0;
    for (final entry in archive.files) {
      if (!entry.isFile) continue;
      if (!entry.name.startsWith('${MediaStorageService.imagesFolderName}/')) {
        continue;
      }
      final safeName = p.basename(entry.name);
      if (safeName.isEmpty) continue;
      final outPath = p.join(
        rootDir.path,
        MediaStorageService.imagesFolderName,
        safeName,
      );
      final outFile = File(outPath);
      await outFile.parent.create(recursive: true);
      await outFile.writeAsBytes(entry.content, flush: true);
      if (!MediaStorageService.isVideoThumbnailPath(safeName)) {
        restoredImages++;
      }
    }

    await repository.importSnapshot(snapshot);

    return BackupImportResult(
      categoriesCount: (snapshot['categories'] as List<dynamic>? ?? []).length,
      shopsCount: (snapshot['shops'] as List<dynamic>? ?? []).length,
      reviewsCount: (snapshot['reviews'] as List<dynamic>? ?? []).length,
      wishlistCount: (snapshot['wishlist_items'] as List<dynamic>? ?? []).length,
      imagesCount: restoredImages,
    );
  }
}
