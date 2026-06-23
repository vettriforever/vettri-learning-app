import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/course_model.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

class CourseDetailScreen extends ConsumerStatefulWidget {
  const CourseDetailScreen({super.key, required this.courseId});
  final String courseId;

  @override
  ConsumerState<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends ConsumerState<CourseDetailScreen> {
  CourseModel? _course;
  bool _loading = true;
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _isVideoLoading = false;
  String? _videoError;
  Timer? _loadingTimer;

  @override
  void initState() {
    super.initState();
    _loadCourse();
  }

  Future<void> _loadCourse() async {
    final c = await ref.read(firestoreServiceProvider).getCourse(widget.courseId);
    if (mounted) {
      setState(() {
        _course = c;
        _loading = false;
      });
    }
  }

  Future<void> _initializeVideo(String url) async {
    // Cancel any existing timer
    _loadingTimer?.cancel();

    // Dispose previous controller if exists
    _videoController?.dispose();
    _videoController = null;

    setState(() {
      _isVideoLoading = true;
      _isVideoInitialized = false;
      _videoError = null;
    });

    // Start timeout timer (15 seconds)
    _loadingTimer = Timer(const Duration(seconds: 15), () {
      if (mounted && !_isVideoInitialized && _isVideoLoading) {
        setState(() {
          _isVideoLoading = false;
          _videoError = 'Video loading timed out. Please try external player.';
        });
      }
    });

    try {
      _videoController = VideoPlayerController.networkUrl(
        Uri.parse(url),
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false),
      );

      await _videoController!.initialize();
      _videoController!.setLooping(false);
      // Auto-play when ready
      await _videoController!.play();

      _loadingTimer?.cancel();

      if (mounted) {
        setState(() {
          _isVideoInitialized = true;
          _isVideoLoading = false;
        });
      }
    } catch (e) {
      _loadingTimer?.cancel();
      if (mounted) {
        setState(() {
          _isVideoLoading = false;
          _videoError = 'Failed to load video. Tap to open in external player.';
        });
      }
    }
  }

  Future<void> _openInExternalPlayer(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  void dispose() {
    _loadingTimer?.cancel();
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final course = _course;
    if (course == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Course')),
        body: const Center(child: Text('Course not found')),
      );
    }

    final theme = Theme.of(context);
    final userAsync = ref.watch(currentUserProvider);
    final purchasedIds = userAsync.valueOrNull?.purchasedCourses ?? [];
    final isUnlocked = !course.isPaid || purchasedIds.contains(course.id);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Video Header
          SliverAppBar(
            expandedHeight: course.type == 'video' && isUnlocked ? 220 : 180,
            pinned: true,
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.arrow_back, color: theme.colorScheme.onSurface),
              ),
              onPressed: () => context.pop(),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: _buildHeader(course, isUnlocked, theme),
            ),
          ),
          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      _buildTypeBadge(course.type, theme),
                      _buildPriceBadge(course, theme),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Description',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    course.description.isNotEmpty ? course.description : 'No description available.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Action Buttons
                  if (!isUnlocked)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => context.push('/pay/${course.id}'),
                        icon: const Icon(Icons.shopping_cart),
                        label: Text('Buy Now - ₹${course.price.toStringAsFixed(0)}'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    )
                  else if (course.contentUrl == null || course.contentUrl!.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning, color: theme.colorScheme.error),
                          const SizedBox(width: 12),
                          Text(
                            'Content link not set.',
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ],
                      ),
                    )
                  else if (course.type == 'pdf')
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => context.push(
                          '/pdf-viewer',
                          extra: {'url': course.contentUrl!, 'title': course.title},
                        ),
                        icon: const Icon(Icons.menu_book_rounded),
                        label: const Text('Read PDF'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(CourseModel course, bool isUnlocked, ThemeData theme) {
    if (course.type == 'video' && isUnlocked && course.contentUrl != null && course.contentUrl!.isNotEmpty) {
      return _ModernVideoPlayer(
        controller: _videoController,
        videoUrl: course.contentUrl!,
        isInitialized: _isVideoInitialized,
        isLoading: _isVideoLoading,
        error: _videoError,
        onInitVideo: () => _initializeVideo(course.contentUrl!),
        onOpenExternal: () => _openInExternalPlayer(course.contentUrl!),
      );
    }

    // Default header
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            theme.colorScheme.primaryContainer,
            theme.colorScheme.surface,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          _getTypeIcon(course.type),
          size: 64,
          color: theme.colorScheme.primary.withValues(alpha: 0.5),
        ),
      ),
    );
  }

  Widget _buildTypeBadge(String type, ThemeData theme) {
    Color color;
    IconData icon;
    switch (type.toLowerCase()) {
      case 'pdf':
        color = Colors.red.shade400;
        icon = Icons.picture_as_pdf_rounded;
        break;
      case 'video':
        color = Colors.blue.shade400;
        icon = Icons.play_circle_rounded;
        break;
      case 'test':
        color = Colors.orange.shade400;
        icon = Icons.quiz_rounded;
        break;
      default:
        color = theme.colorScheme.primary;
        icon = Icons.book_rounded;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            type.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceBadge(CourseModel course, ThemeData theme) {
    final isPaid = course.isPaid;
    final color = isPaid ? Colors.green.shade600 : Colors.grey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isPaid ? Colors.green.withValues(alpha: 0.15) : Colors.grey.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isPaid ? Colors.green.withValues(alpha: 0.3) : Colors.grey.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isPaid ? Icons.lock_rounded : Icons.lock_open_rounded, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            isPaid ? '₹${course.price.toStringAsFixed(0)}' : 'FREE',
            style: theme.textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  IconData _getTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'pdf': return Icons.picture_as_pdf_rounded;
      case 'video': return Icons.play_circle_rounded;
      case 'test': return Icons.quiz_rounded;
      default: return Icons.book_rounded;
    }
  }
}

// Modern Video Player Widget
class _ModernVideoPlayer extends StatefulWidget {
  final VideoPlayerController? controller;
  final String videoUrl;
  final bool isInitialized;
  final bool isLoading;
  final String? error;
  final VoidCallback onInitVideo;
  final VoidCallback onOpenExternal;

  const _ModernVideoPlayer({
    required this.controller,
    required this.videoUrl,
    required this.isInitialized,
    required this.isLoading,
    required this.error,
    required this.onInitVideo,
    required this.onOpenExternal,
  });

  @override
  State<_ModernVideoPlayer> createState() => _ModernVideoPlayerState();
}

class _ModernVideoPlayerState extends State<_ModernVideoPlayer> {
  bool _showControls = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: () {
        if (widget.error != null) {
          widget.onOpenExternal();
        } else if (!widget.isInitialized && !widget.isLoading) {
          widget.onInitVideo();
        } else if (widget.isInitialized) {
          setState(() => _showControls = !_showControls);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Video or placeholder
          if (widget.isInitialized && widget.controller != null)
            Container(
              color: Colors.black,
              child: Center(
                child: AspectRatio(
                  aspectRatio: widget.controller!.value.aspectRatio,
                  child: VideoPlayer(widget.controller!),
                ),
              ),
            )
          else if (widget.isLoading)
            _buildLoadingState()
          else if (widget.error != null)
            _buildErrorState(theme)
          else
            _buildInitialState(theme),

          // Video Controls Overlay
          if (widget.isInitialized && widget.controller != null && _showControls)
            VideoControls(
              controller: widget.controller!,
              isFullScreen: false,
              onToggleFullScreen: _openFullScreen,
            ),
        ],
      ),
    );
  }

  Future<void> _openFullScreen() async {
    final controller = widget.controller;
    if (controller == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FullScreenVideoPage(controller: controller),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _buildLoadingState() {
    return Container(
      color: Colors.black87,
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text('Loading video...', style: TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.red.shade900, Colors.black87],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.play_circle_outline, size: 48, color: Colors.white),
              ),
              const SizedBox(height: 16),
              Text('Tap to try again', style: theme.textTheme.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('Or use external player', style: theme.textTheme.bodySmall?.copyWith(color: Colors.white60)),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: widget.onOpenExternal,
                icon: const Icon(Icons.open_in_new),
                label: const Text('External Player'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInitialState(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.blue.shade800, Colors.blue.shade400],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.play_arrow_rounded, size: 64, color: Colors.white),
            ),
            const SizedBox(height: 20),
            Text('Tap to play video', style: theme.textTheme.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

}

/// Reusable controls overlay: play/pause, mute, fullscreen + seek bar.
/// Rebuilds itself off the controller so position/play state stay live.
class VideoControls extends StatelessWidget {
  final VideoPlayerController controller;
  final bool isFullScreen;
  final VoidCallback onToggleFullScreen;

  const VideoControls({
    super.key,
    required this.controller,
    required this.isFullScreen,
    required this.onToggleFullScreen,
  });

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = two(d.inMinutes.remainder(60));
    final s = two(d.inSeconds.remainder(60));
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final value = controller.value;
          final isMuted = value.volume == 0;
          return Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black54, Colors.transparent, Colors.transparent, Colors.black87],
                stops: [0, 0.2, 0.7, 1],
              ),
            ),
            child: Column(
              children: [
                // Center: play/pause
                Expanded(
                  child: Center(
                    child: GestureDetector(
                      onTap: () {
                        if (value.isPlaying) {
                          controller.pause();
                        } else {
                          // Replay from start if finished
                          if (value.position >= value.duration) {
                            controller.seekTo(Duration.zero);
                          }
                          controller.play();
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          value.isPlaying ? Icons.pause : Icons.play_arrow,
                          size: 48,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                // Bottom: seek bar + times + mute + fullscreen
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 4, 4),
                  child: Row(
                    children: [
                      Text(_fmt(value.position),
                          style: const TextStyle(color: Colors.white, fontSize: 12)),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: VideoProgressIndicator(
                            controller,
                            allowScrubbing: true,
                            colors: const VideoProgressColors(
                              playedColor: Colors.white,
                              bufferedColor: Colors.white38,
                              backgroundColor: Colors.white24,
                            ),
                          ),
                        ),
                      ),
                      Text(_fmt(value.duration),
                          style: const TextStyle(color: Colors.white, fontSize: 12)),
                      _iconBtn(
                        icon: isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        onTap: () => controller.setVolume(isMuted ? 1.0 : 0.0),
                      ),
                      _iconBtn(
                        icon: isFullScreen
                            ? Icons.fullscreen_exit_rounded
                            : Icons.fullscreen_rounded,
                        onTap: onToggleFullScreen,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _iconBtn({required IconData icon, required VoidCallback onTap}) {
    return IconButton(
      icon: Icon(icon, color: Colors.white, size: 22),
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(),
      splashRadius: 20,
    );
  }
}

/// Landscape fullscreen player that shares the same controller, so playback
/// position and mute state carry over seamlessly.
class FullScreenVideoPage extends StatefulWidget {
  final VideoPlayerController controller;
  const FullScreenVideoPage({super.key, required this.controller});

  @override
  State<FullScreenVideoPage> createState() => _FullScreenVideoPageState();
}

class _FullScreenVideoPageState extends State<FullScreenVideoPage> {
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => setState(() => _showControls = !_showControls),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: widget.controller.value.aspectRatio,
                child: VideoPlayer(widget.controller),
              ),
            ),
            if (_showControls)
              VideoControls(
                controller: widget.controller,
                isFullScreen: true,
                onToggleFullScreen: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
    );
  }
}
