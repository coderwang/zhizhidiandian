import 'dart:io';
import 'package:fc_native_video_thumbnail/fc_native_video_thumbnail.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// 单个视频超过体积上限时抛出的异常
class VideoTooLargeException implements Exception {
  const VideoTooLargeException({
    required this.actualBytes,
    required this.maxBytes,
  });

  final int actualBytes;
  final int maxBytes;

  double get actualMb => actualBytes / (1024 * 1024);
  int get maxMb => maxBytes ~/ (1024 * 1024);

  String get message =>
      '单个视频不能超过 ${maxMb}MB（当前约 ${actualMb.toStringAsFixed(1)}MB）';

  @override
  String toString() => message;
}

class MediaStorageService {
  MediaStorageService({this.rootDirOverride});

  final Directory? rootDirOverride;
  Directory? _cachedRootDir;
  static const _uuid = Uuid();
  static const String imagesFolderName = 'review_images';

  /// 图片 + 视频合计最多上传数量
  static const int maxMediaCount = 9;

  /// 单个视频最大限制：200 MB
  static const int maxVideoBytes = 200 * 1024 * 1024;

  static const String videoThumbSuffix = '.thumb.jpg';

  static const Set<String> videoExtensions = {
    '.mp4',
    '.mov',
    '.m4v',
    '.webm',
    '.mkv',
    '.3gp',
    '.avi',
  };

  /// 判断路径是否为视频文件
  static bool isVideoPath(String path) {
    final ext = p.extension(path).toLowerCase();
    return videoExtensions.contains(ext);
  }

  /// 判断路径是否为视频首帧封面图
  static bool isVideoThumbnailPath(String path) {
    return path.toLowerCase().endsWith(videoThumbSuffix);
  }

  /// 获取视频对应的本地首帧缩略图相对路径
  static String videoThumbnailRelativePath(String videoRelativePath) {
    return '$videoRelativePath$videoThumbSuffix';
  }

  Future<Directory> getRootDir() async {
    if (_cachedRootDir != null) return _cachedRootDir!;
    if (rootDirOverride != null) {
      if (!await rootDirOverride!.exists()) {
        await rootDirOverride!.create(recursive: true);
      }
      _cachedRootDir = rootDirOverride!;
      return _cachedRootDir!;
    }
    _cachedRootDir = await getApplicationDocumentsDirectory();
    return _cachedRootDir!;
  }

  /// 同步解析本地媒体文件（根目录已缓存时零异步延迟，避免列表重建闪灰框）
  File? resolveFileSync(String relativePath) {
    final root = _cachedRootDir ?? rootDirOverride;
    if (root == null) return null;
    return File(p.join(root.path, relativePath));
  }

  Future<Directory> getImagesDir() async {
    final root = await getRootDir();
    final dir = Directory(p.join(root.path, imagesFolderName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// 将外部选择的图片压缩并保存到本地应用目录，返回相对路径（例如 review_images/xxx.jpg）
  Future<String> saveCompressedImage(String sourcePath) async {
    final imagesDir = await getImagesDir();
    final fileName = '${_uuid.v4()}.jpg';
    final targetPath = p.join(imagesDir.path, fileName);

    try {
      final result = await FlutterImageCompress.compressAndGetFile(
        sourcePath,
        targetPath,
        quality: 82,
        minWidth: 1440,
        minHeight: 1440,
      );
      if (result != null && await File(result.path).exists()) {
        return p.posix.join(imagesFolderName, p.basename(result.path));
      }
    } catch (_) {
      // 在桌面或测试环境插件不可用时回退到直接拷贝
    }

    final ext =
        p.extension(sourcePath).isNotEmpty ? p.extension(sourcePath) : '.jpg';
    final fallbackName = '${_uuid.v4()}$ext';
    final fallbackPath = p.join(imagesDir.path, fallbackName);
    await File(sourcePath).copy(fallbackPath);
    return p.posix.join(imagesFolderName, fallbackName);
  }

  /// 校验体积并保存视频到本地目录，同时自动抽取首帧作为本地封面缩略图
  Future<String> saveVideo(String sourcePath) async {
    final srcFile = File(sourcePath);
    final size = await srcFile.length();
    if (size > maxVideoBytes) {
      throw VideoTooLargeException(
        actualBytes: size,
        maxBytes: maxVideoBytes,
      );
    }

    final imagesDir = await getImagesDir();
    final rawExt = p.extension(sourcePath).toLowerCase();
    final ext = videoExtensions.contains(rawExt) ? rawExt : '.mp4';
    final fileName = '${_uuid.v4()}$ext';
    final targetPath = p.join(imagesDir.path, fileName);
    await srcFile.copy(targetPath);

    final relPath = p.posix.join(imagesFolderName, fileName);
    await _generateVideoThumbnail(
      videoAbsolutePath: targetPath,
      thumbAbsolutePath: p.join(imagesDir.path, '$fileName$videoThumbSuffix'),
    );
    return relPath;
  }

  /// 若视频首帧封面不存在，尝试补抽首帧并返回封面文件
  Future<File?> ensureVideoThumbnail(String videoRelativePath) async {
    if (!isVideoPath(videoRelativePath)) return null;
    final thumbRel = videoThumbnailRelativePath(videoRelativePath);
    final thumbFile = await resolveFile(thumbRel);
    if (await thumbFile.exists()) return thumbFile;

    final videoFile = await resolveFile(videoRelativePath);
    if (!await videoFile.exists()) return null;

    final ok = await _generateVideoThumbnail(
      videoAbsolutePath: videoFile.path,
      thumbAbsolutePath: thumbFile.path,
    );
    if (ok && await thumbFile.exists()) {
      return thumbFile;
    }
    return null;
  }

  Future<bool> _generateVideoThumbnail({
    required String videoAbsolutePath,
    required String thumbAbsolutePath,
  }) async {
    try {
      final plugin = FcNativeVideoThumbnail();
      return await plugin.saveThumbnailToFile(
        srcFile: videoAbsolutePath,
        destFile: thumbAbsolutePath,
        width: 1080,
        height: 1080,
        format: 'jpeg',
        quality: 82,
      );
    } catch (_) {
      // 在桌面/单元测试环境原生通道不可用时安全降级
      return false;
    }
  }

  Future<File> resolveFile(String relativePath) async {
    final root = await getRootDir();
    return File(p.join(root.path, relativePath));
  }

  /// 计算本地媒体（图片+视频+封面）占用字节数
  Future<int> calculateStorageBytes() async {
    final dir = await getImagesDir();
    int total = 0;
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        total += await entity.length();
      }
    }
    return total;
  }

  /// 清理数据库中已不再引用的孤儿图片/视频及其首帧封面，返回清理数量
  Future<int> cleanOrphanImages(Set<String> referencedRelativePaths) async {
    final dir = await getImagesDir();
    final referencedBasenames = <String>{};
    for (final relPath in referencedRelativePaths) {
      referencedBasenames.add(p.basename(relPath));
      if (isVideoPath(relPath)) {
        referencedBasenames.add(
          p.basename(videoThumbnailRelativePath(relPath)),
        );
      }
    }
    int removed = 0;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) {
        if (!referencedBasenames.contains(p.basename(entity.path))) {
          await entity.delete();
          removed++;
        }
      }
    }
    return removed;
  }
}
