// import 'package:flutter/material.dart';
// import 'package:lucide_icons/lucide_icons.dart';
// import 'package:provider/provider.dart';
// import '../core/constants/constants.dart';
// import '../services/auth_service.dart';

// class MaintenanceOverlay extends StatelessWidget {
//   const MaintenanceOverlay({Key? key}) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     final isDark = Theme.of(context).brightness == Brightness.dark;

//     return Scaffold(
//       backgroundColor: AppColors.background,
//       body: Center(
//         child: Padding(
//           padding: const EdgeInsets.all(AppSizes.xxl),
//           child: Column(
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               const Icon(LucideIcons.construction, size: 80, color: AppColors.error),
//               const SizedBox(height: AppSizes.xl),
//               Text(
//                 'System under Maintenance',
//                 textAlign: TextAlign.center,
//                 style: Theme.of(context).textTheme.headlineSmall?.copyWith(
//                       fontWeight: FontWeight.bold,
//                       color: isDark ? Colors.white : AppColors.textDark,
//                     ),
//               ),
//               const SizedBox(height: AppSizes.md),
//               Text(
//                 'We are currently performing scheduled maintenance to improve your experience. Please check back later.',
//                 textAlign: TextAlign.center,
//                 style: TextStyle(
//                   fontSize: 16,
//                   color: isDark ? Colors.white70 : AppColors.textBody,
//                 ),
//               ),
//               const SizedBox(height: AppSizes.xxl),

//               // Optional: Provide a logout button in case they need to switch account
//               TextButton.icon(
//                 onPressed: () => context.read<AuthService>().logout(),
//                 icon: const Icon(LucideIcons.logOut, size: 18),
//                 label: const Text('Logout'),
//                 style: TextButton.styleFrom(
//                   foregroundColor: AppColors.textMuted,
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

class MaintenanceOverlay extends StatelessWidget {
  const MaintenanceOverlay({
    super.key,
    required this.onCheckStatus,
    this.isChecking = false,
    this.onContactSupport,
    this.iconAsset = 'assets/images/maintenance_overlay_icon.png',
  });

  final VoidCallback onCheckStatus;
  final bool isChecking;
  final VoidCallback? onContactSupport;
  final String iconAsset;

  static const _blueTop = Color(0xFF6366F1);
  static const _blueBottom = Color(0xFF4F46E5);
  static const _title = 'Under\nMaintenance';
  static const _message =
      'Sherize is currently undergoing scheduled maintenance '
      'to improve your experience. We will be back shortly.';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black54,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              final outerPad = w < 360 ? 12.0 : 16.0;
              final cardWidth = math.min(w - outerPad * 2, 420.0);
              final compact = cardWidth < 330 || h < 560;

              final innerPad = (cardWidth * 0.07).clamp(20.0, 32.0);
              final tileSize = math.min(
                (cardWidth * 0.44).clamp(96.0, 176.0),
                (h * 0.28).clamp(80.0, 176.0),
              );
              final titleSize = (cardWidth * 0.086).clamp(24.0, 34.0);
              final buttonHeight = (cardWidth * 0.13).clamp(44.0, 56.0);

              return Padding(
                padding: EdgeInsets.all(outerPad),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 420,
                      maxHeight: h - outerPad * 2,
                    ),
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        borderRadius: BorderRadius.all(Radius.circular(28)),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [_blueTop, _blueBottom],
                        ),
                      ),
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            innerPad,
                            compact ? 24 : 32,
                            innerPad,
                            innerPad,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(
                                child: Container(
                                  width: tileSize,
                                  height: tileSize,
                                  padding: EdgeInsets.all(tileSize * 0.10),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.13),
                                    borderRadius:
                                        BorderRadius.circular(tileSize * 0.24),
                                  ),
                                  child: Image.asset(
                                    iconAsset,
                                    fit: BoxFit.contain,
                                    excludeFromSemantics: true,
                                    errorBuilder: (_, __, ___) => Icon(
                                      LucideIcons.wrench,
                                      size: tileSize * 0.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: compact ? 24 : 40),
                              Semantics(
                                header: true,
                                child: Text(
                                  _title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .displaySmall
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontSize: titleSize,
                                        fontWeight: FontWeight.w700,
                                        height: 1.15,
                                      ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                _message,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                              SizedBox(height: compact ? 24 : 32),
                              FilledButton(
                                onPressed: isChecking ? null : onCheckStatus,
                                style: FilledButton.styleFrom(
                                  minimumSize: Size.fromHeight(buttonHeight),
                                  backgroundColor: Colors.white,
                                  foregroundColor: _blueBottom,
                                  disabledBackgroundColor: Colors.white70,
                                  disabledForegroundColor: _blueBottom,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: Text(
                                  isChecking ? 'Checking...' : 'Check Status',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              SizedBox(
                                height: 44,
                                child: onContactSupport == null
                                    ? null
                                    : Center(
                                        child: TextButton(
                                          onPressed: onContactSupport,
                                          style: TextButton.styleFrom(
                                            foregroundColor: Colors.white,
                                            minimumSize: const Size(64, 44),
                                          ),
                                          child: const Text(
                                            'Contact Support',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
          },
        ),
      ),
    );
  }
}
