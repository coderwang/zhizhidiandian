import 'dart:io';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class MediaStorageService {
  MediaStorageService({this.rootDirOverride});

  final Directory? rootDirOverride;
  Directory? _cachedRootDir;
  static const _uuid = Uuid();
  static const String imagesFolderName = 'review_images';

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

  /// 同步解析本地图片文件（根目录已缓存时零异步延迟，避免列表重建闪灰框）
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

    final ext = p.extension(sourcePath).isNotEmpty ? p.extension(sourcePath) : '.jpg';
    final fallbackName = '${_uuid.v4()}$ext';
    final fallbackPath = p.join(imagesDir.path, fallbackName);
    await File(sourcePath).copy(fallbackPath);
    return p.posix.join(imagesFolderName, fallbackName);
  }

  Future<File> resolveFile(String relativePath) async {
    final root = await getRootDir();
    return File(p.join(root.path, relativePath));
  }

  /// 计算本地图片占用字节数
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

  /// 清理数据库中已不再引用的孤儿图片，返回清理数量
  Future<int> cleanOrphanImages(Set<String> referencedRelativePaths) async {
    final dir = await getImagesDir();
    final referencedBasenames = referencedRelativePaths.map(p.basename).toSet();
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
