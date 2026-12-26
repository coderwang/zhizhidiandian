import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/media_storage_service.dart';
import '../../../core/widgets/gentle_widgets.dart';
import '../../../providers/app_providers.dart';

/// 全屏媒体查看器（支持照片双指缩放查看与本地视频播放）
class PhotoGalleryScreen extends StatefulWidget {
  const PhotoGalleryScreen({
    super.key,
    required this.relativePaths,
    this.initialIndex = 0,
    this.onSetAsCover,
  });

  final List<String> relativePaths;
  final int initialIndex;

  /// 编辑页预览时可选传入：一键将当前项设为封面
  final void Function(int index)? onSetAsCover;

  @override
  State<PhotoGalleryScreen> createState() => _PhotoGalleryScreenState();
}

class _PhotoGalleryScreenState extends State<PhotoGalleryScreen> {
  late final PageController _pageCtrl;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(
      0,
      widget.relativePaths.isEmpty ? 0 : widget.relativePaths.length - 1,
    );
    _pageCtrl = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canSetCover = widget.onSetAsCover != null && _currentIndex > 0;
    return Scaffold(
      backgroundColor: const Color(0xFF141816),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          '${_currentIndex + 1} / ${widget.relativePaths.length}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        actions: [
          if (canSetCover)
            TextButton(
              onPressed: () {
                widget.onSetAsCover!(_currentIndex);
                Navigator.of(context).pop();
              },
              child: const Text(
                '设为封面',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      body: PageView.builder(
        controller: _pageCtrl,
        itemCount: widget.relativePaths.length,
        onPageChanged: (idx) => setState(() => _currentIndex = idx),
        itemBuilder: (context, index) {
          final relPath = widget.relativePaths[index];
          if (MediaStorageService.isVideoPath(relPath)) {
            return _LocalVideoPlayerPage(
              key: ValueKey(relPath),
              relativePath: relPath,
              isActive: index == _currentIndex,
            );
          }
          return Center(
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 4.0,
              child: LocalReviewImage(
                relativePath: relPath,
                fit: BoxFit.contain,
                showVideoBadge: false,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LocalVideoPlayerPage extends ConsumerStatefulWidget {
  const _LocalVideoPlayerPage({
    super.key,
    required this.relativePath,
    required this.isActive,
  });

  final String relativePath;
  final bool isActive;

  @override
  ConsumerState<_LocalVideoPlayerPage> createState() =>
      _LocalVideoPlayerPageState();
}

class _LocalVideoPlayerPageState extends ConsumerState<_LocalVideoPlayerPage> {
  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _failed = false;
  bool _muted = false;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  @override
  void didUpdateWidget(covariant _LocalVideoPlayerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ctrl = _controller;
    if (ctrl == null || !_initialized) return;
    if (oldWidget.isActive && !widget.isActive) {
      ctrl.pause();
    } else if (!oldWidget.isActive && widget.isActive) {
      ctrl.play();
    }
  }

  Future<void> _initPlayer() async {
    try {
      final storage = ref.read(mediaStorageProvider);
      final File file = await storage.resolveFile(widget.relativePath);
      if (!await file.exists()) {
        if (mounted) setState(() => _failed = true);
        return;
      }

      final ctrl = VideoPlayerController.file(file);
      _controller = ctrl;
      await ctrl.initialize();
      await ctrl.setLooping(true);
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() => _initialized = true);
      if (widget.isActive) {
        await ctrl.play();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlayPause() {
    final ctrl = _controller;
    if (ctrl == null || !_initialized) return;
    if (ctrl.value.isPlaying) {
      ctrl.pause();
    } else {
      ctrl.play();
    }
    setState(() => _showControls = true);
  }

  void _toggleMute() {
    final ctrl = _controller;
    if (ctrl == null || !_initialized) return;
    setState(() => _muted = !_muted);
    ctrl.setVolume(_muted ? 0.0 : 1.0);
  }

  String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds.clamp(0, 359999);
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Stack(
        alignment: Alignment.center,
        children: [
          LocalReviewImage(
            relativePath: widget.relativePath,
            fit: BoxFit.contain,
            showVideoBadge: false,
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.videocam_off_outlined,
                    color: Colors.white70, size: 18),
                SizedBox(width: 8),
                Text(
                  '当前环境暂无法播放该视频',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (!_initialized || _controller == null) {
      return Stack(
        alignment: Alignment.center,
        children: [
          LocalReviewImage(
            relativePath: widget.relativePath,
            fit: BoxFit.contain,
            showVideoBadge: false,
          ),
          const CircularProgressIndicator(
            strokeWidth: 2.5,
            color: Colors.white,
          ),
        ],
      );
    }

    final ctrl = _controller!;
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: ctrl,
      builder: (context, value, _) {
        final durationMs = value.duration.inMilliseconds;
        final positionMs = value.position.inMilliseconds.clamp(
          0,
          durationMs > 0 ? durationMs : 1,
        );
        final aspectRatio =
            value.aspectRatio > 0 ? value.aspectRatio : (16 / 9);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _togglePlayPause,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Center(
                child: AspectRatio(
                  aspectRatio: aspectRatio,
                  child: VideoPlayer(ctrl),
                ),
              ),
              if (!value.isPlaying)
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.52),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                      width: 1.8,
                    ),
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 38,
                  ),
                ),
              if (_showControls)
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 16,
                  child: SafeArea(
                    top: false,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: _togglePlayPause,
                            icon: Icon(
                              value.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          Text(
                            _formatDuration(value.position),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6,
                                ),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 12,
                                ),
                                activeTrackColor: AppColors.primary,
                                inactiveTrackColor:
                                    Colors.white.withValues(alpha: 0.28),
                                thumbColor: Colors.white,
                              ),
                              child: Slider(
                                value: positionMs.toDouble(),
                                min: 0,
                                max: (durationMs > 0 ? durationMs : 1)
                                    .toDouble(),
                                onChanged: durationMs <= 0
                                    ? null
                                    : (v) {
                                        ctrl.seekTo(
                                          Duration(milliseconds: v.round()),
                                        );
                                      },
                              ),
                            ),
                          ),
                          Text(
                            _formatDuration(value.duration),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: _toggleMute,
                            icon: Icon(
                              _muted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
