

import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../../core/constants/constants.dart';
import '../../routes.dart';
import '../../services/auth_service.dart';

/// First screen shown to new users: intro video, headline and "Get Started".
///
/// The video only loads after the entrance animation finishes, and only plays
/// while the app is in the foreground, this route is on top and the video is
/// on screen.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver, RouteAware {
  static const String _assetName = 'assets/plant_growth_new.mp4';

  late final AnimationController _animController;
  late final CurvedAnimation _fadeIn;
  late final CurvedAnimation _slideCurve;
  late final Animation<Offset> _slideUp;

  final ScrollController _scrollController = ScrollController();
  final GlobalKey _videoKey = GlobalKey();

  VideoPlayerController? _videoController;
  ModalRoute<void>? _route;

  bool _videoError = false;
  bool _routeIsActive = true;
  bool _appIsActive = true;
  bool _videoIsVisible = true;
  bool _playbackSyncRunning = false;
  bool _playbackSyncPending = false;
  bool _visibilityCheckScheduled = false;
  bool _navigating = false;

  // ─── Lifecycle ────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appIsActive =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _scrollController.addListener(_scheduleVisibilityCheck);

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..addStatusListener(_onEntranceStatus);
    _fadeIn = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideCurve =
        CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic);
    _slideUp = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero)
        .animate(_slideCurve);
    _animController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // (Re)subscribe to route changes so playback pauses when covered.
    final route = ModalRoute.of<void>(context);
    if (route != _route) {
      if (_route != null) AppRoutes.routeObserver.unsubscribe(this);
      _route = route;
      if (route != null) AppRoutes.routeObserver.subscribe(this, route);
    }
    _scheduleVisibilityCheck();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppRoutes.routeObserver.unsubscribe(this);
    _scrollController
      ..removeListener(_scheduleVisibilityCheck)
      ..dispose();
    _fadeIn.dispose();
    _slideCurve.dispose();
    _animController.dispose();
    final controller = _videoController;
    _videoController = null;
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  void _onEntranceStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) _maybeInitializeVideo();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsActive = state == AppLifecycleState.resumed;
    _maybeInitializeVideo();
    unawaited(_syncVideoPlayback());
  }

  // ─── RouteAware ───────────────────────────────────────────────────────────

  @override
  void didPush() {
    _routeIsActive = true;
    _maybeInitializeVideo();
    unawaited(_syncVideoPlayback());
  }

  @override
  void didPushNext() {
    _routeIsActive = false;
    unawaited(_syncVideoPlayback());
  }

  @override
  void didPopNext() {
    _routeIsActive = true;
    _maybeInitializeVideo();
    _scheduleVisibilityCheck();
  }

  // ─── Actions ──────────────────────────────────────────────────────────────

  Future<void> _getStarted() async {
    if (_navigating) return; // Ignore double taps.
    _navigating = true;
    try {
      await context.read<AuthService>().completeOnboarding();
    } catch (error) {
      // Not fatal: user simply sees onboarding again next launch.
      debugPrint('Could not persist onboarding completion: $error');
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(AppRoutes.login);
  }

  void _openAdminLogin() =>
      Navigator.of(context).pushNamed(AppRoutes.adminLogin);

  // ─── Video ────────────────────────────────────────────────────────────────

  bool get _canPlay =>
      mounted &&
      _appIsActive &&
      _routeIsActive &&
      _videoIsVisible &&
      !_videoError;

  void _maybeInitializeVideo() {
    if (_canPlay &&
        _animController.status == AnimationStatus.completed &&
        _videoController == null) {
      unawaited(_initVideo());
    }
  }

  Future<void> _initVideo() async {
    if (!mounted || _videoController != null) return;

    // Web serves assets under `assets/<key>`; the key already starts with
    // `assets/`, so resolve against the page base to support any sub-path.
    final controller = kIsWeb
        ? VideoPlayerController.networkUrl(
            Uri.base.resolve('assets/$_assetName'),
          )
        : VideoPlayerController.asset(_assetName);

    // Assigned before init so dispose() can clean up a pending load.
    _videoController = controller;

    try {
      await controller.initialize();
      if (!mounted || !identical(_videoController, controller)) return;

      await controller.setLooping(false);
      await controller.setVolume(0.0);
      if (mounted) {
        setState(() {});
        _scheduleVisibilityCheck();
      }
    } catch (e) {
      if (identical(_videoController, controller)) {
        _videoController = null;
        await controller.dispose();
      }
      debugPrint('OnboardingScreen: video init failed — $e');
      if (mounted) setState(() => _videoError = true);
    }
  }

  /// Checks once per frame (at most) whether the video is inside the viewport.
  void _scheduleVisibilityCheck() {
    if (_visibilityCheckScheduled || !mounted) return;
    _visibilityCheckScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _visibilityCheckScheduled = false;
      if (!mounted) return;

      final box = _videoKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;

      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;
      _videoIsVisible = bottom > 0 && top < MediaQuery.sizeOf(context).height;

      _maybeInitializeVideo();
      unawaited(_syncVideoPlayback());
    });
  }

  /// Plays or pauses to match the current state. Calls made while a sync is
  /// in flight are coalesced into one more pass instead of overlapping.
  Future<void> _syncVideoPlayback() async {
    if (_playbackSyncRunning) {
      _playbackSyncPending = true;
      return;
    }
    _playbackSyncRunning = true;

    try {
      do {
        _playbackSyncPending = false;
        final controller = _videoController;
        if (controller == null) {
          _maybeInitializeVideo();
          continue;
        }

        final value = controller.value;
        if (!value.isInitialized) continue;

        // Plays once: never restarts after reaching the end.
        final shouldPlay = _canPlay && value.position < value.duration;
        if (shouldPlay && !value.isPlaying) {
          await controller.play();
        } else if (!shouldPlay && value.isPlaying) {
          await controller.pause();
        }
      } while (_playbackSyncPending);
    } catch (error) {
      debugPrint('OnboardingScreen: video playback update failed — $error');
    } finally {
      _playbackSyncRunning = false;
      if (_playbackSyncPending && mounted) {
        _playbackSyncPending = false;
        unawaited(_syncVideoPlayback());
      }
    }
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // sizeOf only rebuilds on size changes, not on insets/keyboard.
    final screenSize = MediaQuery.sizeOf(context);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          const _Background(),
          SafeArea(
            child: FadeTransition(
              opacity: _fadeIn,
              child: SlideTransition(
                position: _slideUp,
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Column(
                        children: [
                          SizedBox(height: screenSize.height * 0.07),
                          _OnboardingVideo(
                            key: _videoKey,
                            size: screenSize.width * 0.85,
                            controller: _videoController,
                            hasError: _videoError,
                          ),
                          SizedBox(height: screenSize.height * 0.05),
                          const _Headline(),
                          const SizedBox(height: 40),
                          _GetStartedButton(onTap: _getStarted),
                          const SizedBox(height: 12),
                          TextButton.icon(
                            onPressed: _openAdminLogin,
                            icon: const Icon(
                              LucideIcons.shieldCheck,
                              size: 16,
                              color: Colors.black45,
                            ),
                            label: const Text(
                              'Admin? Login here',
                              style: TextStyle(
                                color: Colors.black54,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const Spacer(),
                        ],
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
  }
}

// ─── Presentational widgets ──────────────────────────────────────────────────

/// Soft gradient wash with two decorative circles.
class _Background extends StatelessWidget {
  const _Background();

  static final BoxDecoration _wash = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        AppColors.primary.withValues(alpha: 0.10),
        Colors.white,
        Colors.white,
      ],
      stops: const [0.0, 0.45, 1.0],
    ),
  );

  static final BoxDecoration _largeCircle = BoxDecoration(
    shape: BoxShape.circle,
    color: AppColors.primary.withValues(alpha: 0.07),
  );

  static final BoxDecoration _smallCircle = BoxDecoration(
    shape: BoxShape.circle,
    color: AppColors.primary.withValues(alpha: 0.05),
  );

  @override
  Widget build(BuildContext context) {
    // Static layer: isolated so the entrance animation doesn't repaint it.
    return Positioned.fill(
      child: RepaintBoundary(
        child: Stack(
          children: [
            Positioned.fill(child: DecoratedBox(decoration: _wash)),
            Positioned(
              top: -80,
              right: -60,
              child: Container(
                width: 220,
                height: 220,
                decoration: _largeCircle,
              ),
            ),
            Positioned(
              top: 180,
              left: -90,
              child: Container(
                width: 170,
                height: 170,
                decoration: _smallCircle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Square video card; spinner while loading, empty space if the video fails.
class _OnboardingVideo extends StatelessWidget {
  const _OnboardingVideo({
    super.key,
    required this.size,
    required this.controller,
    required this.hasError,
  });

  final double size;
  final VideoPlayerController? controller;
  final bool hasError;

  static final BoxDecoration _cardDecoration = BoxDecoration(
    color: AppColors.primary.withValues(alpha: 0.05),
    borderRadius: BorderRadius.circular(32),
    boxShadow: [
      BoxShadow(
        color: AppColors.primary.withValues(alpha: 0.18),
        blurRadius: 30,
        offset: const Offset(0, 14),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final vc = controller;
    final ready = vc != null && vc.value.isInitialized;

    return Center(
      child: SizedBox(
        width: size,
        height: size,
        child: hasError
            ? const SizedBox.shrink()
            : Container(
                clipBehavior: Clip.antiAlias,
                decoration: _cardDecoration,
                child: ready
                    // Video frames repaint every tick; keep that local.
                    ? RepaintBoundary(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: vc.value.size.width,
                            height: vc.value.size.height,
                            child: VideoPlayer(vc),
                          ),
                        ),
                      )
                    : const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                          strokeWidth: 2,
                        ),
                      ),
              ),
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        Text(
          'Grow with Sherize',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textDark,
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
        SizedBox(height: 12),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            'Join our network. Complete tasks, earn securely, and let your career blossom.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black54,
              fontSize: 15,
              height: 1.6,
            ),
          ),
        ),
      ],
    );
  }
}

/// Full-width gradient primary button.
class _GetStartedButton extends StatelessWidget {
  const _GetStartedButton({required this.onTap});

  final VoidCallback onTap;

  static final BorderRadius _radius = BorderRadius.circular(AppSizes.radiusLg);

  static final BoxDecoration _decoration = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        AppColors.primary,
        AppColors.primary.withValues(alpha: 0.78),
      ],
    ),
    borderRadius: _radius,
    boxShadow: [
      BoxShadow(
        color: AppColors.primary.withValues(alpha: 0.35),
        blurRadius: 20,
        offset: const Offset(0, 8),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: Container(
        width: double.infinity,
        height: 58,
        decoration: _decoration,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: _radius,
            onTap: onTap,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Get Started',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: 10),
                Icon(LucideIcons.arrowRight, size: 22, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
