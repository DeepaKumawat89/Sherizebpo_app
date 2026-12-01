import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/constants.dart';

/// Branded splash shown while startup and route resolution complete.
class SplashScreen extends StatelessWidget {
  const SplashScreen();

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: const Color(0xFFF8FAFC),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFF8FAFC),
                Color(0xFFF1F5FF),
                Color(0xFFF0FDFA),
              ],
              stops: [0, 0.56, 1],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const Positioned(
                top: -110,
                right: -80,
                child: _SplashOrb(
                  size: 260,
                  color: AppColors.primary,
                  opacity: 0.08,
                ),
              ),
              const Positioned(
                bottom: -130,
                left: -90,
                child: _SplashOrb(
                  size: 300,
                  color: AppColors.teal,
                  opacity: 0.08,
                ),
              ),
              const Positioned(
                top: 150,
                left: -45,
                child: _SplashOrb(
                  size: 110,
                  color: AppColors.accent,
                  opacity: 0.06,
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
                  child: Column(
                    children: [
                      const Spacer(flex: 3),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.88, end: 1),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutBack,
                        builder: (context, value, child) => Opacity(
                          opacity: value.clamp(0.0, 1.0).toDouble(),
                          child: Transform.scale(scale: value, child: child),
                        ),
                        child: Container(
                          width: 210,
                          height: 210,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(36),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.95),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.10),
                                blurRadius: 38,
                                offset: const Offset(0, 18),
                              ),
                              BoxShadow(
                                color: AppColors.secondary.withValues(alpha: 0.05),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Image.asset(
                            'assets/images/sherize_logo.png',
                            fit: BoxFit.contain,
                            semanticLabel: 'Sherize',
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),
                      const Text(
                        'Work. Grow. Rise.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textDark,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.35,
                        ),
                      ),
                      const SizedBox(height: 9),
                      const Text(
                        'Your workspace, ready for what\'s next.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                        ),
                      ),
                      const Spacer(flex: 2),
                      SizedBox(
                        width: 96,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: const LinearProgressIndicator(
                            minHeight: 3,
                            backgroundColor: AppColors.primaryMuted,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'PREPARING YOUR WORKSPACE',
                        style: TextStyle(
                          color: AppColors.textPlaceholder,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SplashOrb extends StatelessWidget {
  const _SplashOrb({
    required this.size,
    required this.color,
    required this.opacity,
  });

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: opacity),
        ),
      ),
    );
  }
}
