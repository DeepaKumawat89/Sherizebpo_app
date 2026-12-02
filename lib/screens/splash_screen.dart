import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/constants.dart';

/// Initial branded screen shown while the app loads.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  static const String _logoAsset = 'assets/images/sherize_logo.png';
  static const double _maxLogoSize = 420;
  static const double _logoScreenRatio = 0.95;

  // Built once and reused across rebuilds.
  static final SystemUiOverlayStyle _overlayStyle =
      SystemUiOverlayStyle.dark.copyWith(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: AppColors.background,
    systemNavigationBarIconBrightness: Brightness.dark,
  );

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _overlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Logo nearly fills the shorter side of the safe area, capped at 420.
              final logoSize = math.min(
                constraints.biggest.shortestSide * _logoScreenRatio,
                _maxLogoSize,
              );

              return Stack(
                alignment: Alignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _BrandBlock(logoSize: logoSize),
                  ),
                  const Align(
                    alignment: Alignment.bottomCenter,
                    child: _LoadingBar(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Centered brand logo.
class _BrandBlock extends StatelessWidget {
  const _BrandBlock({required this.logoSize});

  final double logoSize;

  @override
  Widget build(BuildContext context) {
    // Decode the image at display resolution instead of its full size.
    final cacheSize =
        (logoSize * MediaQuery.devicePixelRatioOf(context)).round();

    return Image.asset(
      SplashScreen._logoAsset,
      width: logoSize,
      height: logoSize,
      cacheWidth: cacheSize > 0 ? cacheSize : null,
      fit: BoxFit.contain,
      semanticLabel: 'Sherize',
      // Keeps the layout stable if the asset fails to load.
      errorBuilder: (_, __, ___) =>
          SizedBox(width: logoSize, height: logoSize),
    );
  }
}

/// Indeterminate progress bar pinned to the bottom.
class _LoadingBar extends StatelessWidget {
  const _LoadingBar();

  @override
  Widget build(BuildContext context) {
    // Isolates the continuous animation so the rest of the screen isn't repainted.
    return const Padding(
      padding: EdgeInsets.only(bottom: 24),
      child: RepaintBoundary(
        child: SizedBox(
          width: 104,
          child: ClipRRect(
            borderRadius: BorderRadius.all(Radius.circular(8)),
            child: LinearProgressIndicator(
              minHeight: 3,
              backgroundColor: AppColors.primaryMuted,
              color: AppColors.primary,
              semanticsLabel: 'Loading Sherize',
            ),
          ),
        ),
      ),
    );
  }
}
