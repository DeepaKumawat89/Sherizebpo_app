import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/constants.dart';
import '../../../core/theme/app_decorations.dart';

/// Shared themed shell for support content that has its own named route.
class StandaloneSupportScreen extends StatelessWidget {
  const StandaloneSupportScreen({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        toolbarHeight: 76,
        centerTitle: false,
        backgroundColor: isDark ? AppColors.secondary : AppColors.primaryDark,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        flexibleSpace: DecoratedBox(
          decoration: BoxDecoration(
            gradient: isDark
                ? AppDecorations.darkGradient
                : AppDecorations.primaryGradient,
          ),
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(AppSizes.radiusXxl),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        leading: IconButton(
          icon: const Icon(
            LucideIcons.arrowLeft,
            color: Colors.white,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: child,
    );
  }
}
