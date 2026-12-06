// import 'package:flutter/material.dart';
// import 'package:lucide_icons/lucide_icons.dart';
// import 'package:provider/provider.dart';

// import '../core/constants/constants.dart';
// import '../services/network_connectivity_service.dart';

// /// Keeps the current navigator mounted and covers it only while internet
// /// access is unavailable. This preserves auth state, routes, and cached data.
// class NoInternetGate extends StatelessWidget {
//   const NoInternetGate({
//     super.key,
//     required this.child,
//     this.startupChild,
//   });

//   final Widget child;
//   final Widget? startupChild;

//   @override
//   Widget build(BuildContext context) {
//     final network = context.watch<NetworkConnectivityService>();
//     final blocked = network.status != InternetStatus.online;
//     final initialCheck = network.status == InternetStatus.checking;

//     return Stack(
//       fit: StackFit.expand,
//       children: [
//         ExcludeFocus(
//           excluding: blocked,
//           child: ExcludeSemantics(
//             excluding: blocked,
//             child: IgnorePointer(ignoring: blocked, child: child),
//           ),
//         ),
//         if (initialCheck)
//           startupChild ?? child
//         else if (network.isOffline)
//           _NoInternetScreen(
//             checking: network.isChecking,
//             onRetry: network.checkNow,
//           ),
//       ],
//     );
//   }
// }

// class _NoInternetScreen extends StatelessWidget {
//   const _NoInternetScreen({
//     required this.checking,
//     required this.onRetry,
//   });

//   final bool checking;
//   final Future<void> Function() onRetry;

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: AppColors.background,
//       body: SafeArea(
//         child: LayoutBuilder(
//           builder: (context, constraints) => SingleChildScrollView(
//             padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
//             child: ConstrainedBox(
//               constraints: BoxConstraints(
//                 minHeight: constraints.maxHeight - 64,
//               ),
//               child: Center(
//                 child: ConstrainedBox(
//                   constraints: const BoxConstraints(maxWidth: 420),
//                   child: Column(
//                     mainAxisSize: MainAxisSize.min,
//                     children: [
//                       Container(
//                         width: 112,
//                         height: 112,
//                         decoration: BoxDecoration(
//                           color: AppColors.primarySoft,
//                           shape: BoxShape.circle,
//                           border: Border.all(color: AppColors.primaryMuted),
//                           boxShadow: [
//                             BoxShadow(
//                               color: AppColors.primary.withValues(alpha: 0.12),
//                               blurRadius: 28,
//                               offset: const Offset(0, 12),
//                             ),
//                           ],
//                         ),
//                         child: const Icon(
//                           LucideIcons.wifiOff,
//                           size: 48,
//                           color: AppColors.primary,
//                         ),
//                       ),
//                       const SizedBox(height: 32),
//                       Text(
//                         'No Internet Connection',
//                         textAlign: TextAlign.center,
//                         style: Theme.of(context).textTheme.headlineSmall?.copyWith(
//                               color: AppColors.textDark,
//                               fontWeight: FontWeight.w700,
//                             ),
//                       ),
//                       const SizedBox(height: 12),
//                       Text(
//                         'Sherize will reconnect automatically. Check your Wi-Fi or mobile data, then try again.',
//                         textAlign: TextAlign.center,
//                         style: Theme.of(context).textTheme.bodyLarge?.copyWith(
//                               color: AppColors.textMuted,
//                               height: 1.55,
//                             ),
//                       ),
//                       const SizedBox(height: 28),
//                       SizedBox(
//                         width: double.infinity,
//                         child: FilledButton.icon(
//                           onPressed: checking ? null : onRetry,
//                           icon: checking
//                               ? const SizedBox.square(
//                                   dimension: 18,
//                                   child: CircularProgressIndicator(
//                                     strokeWidth: 2,
//                                     color: Colors.white,
//                                   ),
//                                 )
//                               : const Icon(LucideIcons.refreshCw, size: 19),
//                           label: Text(checking ? 'Checking...' : 'Retry'),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }

import 'dart:math' as math;

import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../services/network_connectivity_service.dart';

Future<void> _openWifiSettings() =>
    AppSettings.openAppSettings(type: AppSettingsType.wifi);

/// Keeps the current navigator mounted and covers it only while internet
/// access is unavailable. This preserves auth state, routes, and cached data.
class NoInternetGate extends StatefulWidget {
  const NoInternetGate({
    super.key,
    required this.child,
    this.startupChild,
    this.showCheckingOverlay = true,
    this.showOfflineOverlay = true,
    this.onOpenSettings = _openWifiSettings,
    this.iconAsset = 'assets/images/no-internet_icon.png',
  });

  final Widget child;
  final Widget? startupChild;
  final bool showCheckingOverlay;
  final bool showOfflineOverlay;
  final Future<void> Function() onOpenSettings;
  final String iconAsset;

  @override
  State<NoInternetGate> createState() => _NoInternetGateState();
}

class _NoInternetGateState extends State<NoInternetGate> {
  NetworkConnectivityService? _network;
  bool _dismissedForCurrentOutage = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final network = context.read<NetworkConnectivityService>();
    if (identical(network, _network)) return;
    _network?.removeListener(_handleConnectivityChange);
    _network = network;
    network.addListener(_handleConnectivityChange);
  }

  void _handleConnectivityChange() {
    if (mounted &&
        _dismissedForCurrentOutage &&
        (_network?.isOnline ?? false)) {
      setState(() => _dismissedForCurrentOutage = false);
    }
  }

  Future<void> _dismissAndRetry() async {
    if (!_dismissedForCurrentOutage) {
      setState(() => _dismissedForCurrentOutage = true);
    }
    final network = _network;
    if (network != null) await network.checkNow();
  }

  @override
  void dispose() {
    _network?.removeListener(_handleConnectivityChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (status, isOffline, isChecking) = context.select<
        NetworkConnectivityService,
        (InternetStatus, bool, bool)>((s) => (s.status, s.isOffline, s.isChecking));
    final showingCheck =
        widget.showCheckingOverlay && status == InternetStatus.checking;
    final showingOffline = widget.showOfflineOverlay &&
        isOffline &&
        !_dismissedForCurrentOutage;
    final blocked = showingCheck || showingOffline;

    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: blocked,
          child: ExcludeSemantics(
            excluding: blocked,
            child: IgnorePointer(ignoring: blocked, child: widget.child),
          ),
        ),
        if (showingCheck)
          widget.startupChild ?? const SizedBox.shrink()
        else if (showingOffline)
          _NoInternetScreen(
            checking: isChecking,
            iconAsset: widget.iconAsset,
            onRetry: _dismissAndRetry,
            onOpenSettings: widget.onOpenSettings,
          ),
      ],
    );
  }
}

class _NoInternetScreen extends StatelessWidget {
  const _NoInternetScreen({
    required this.checking,
    required this.iconAsset,
    required this.onRetry,
    required this.onOpenSettings,
  });

  final bool checking;
  final String iconAsset;
  final Future<void> Function() onRetry;
  final Future<void> Function() onOpenSettings;

  static const _blueTop = Color(0xFF6366F1);
  static const _blueBottom = Color(0xFF4F46E5);
  static const _title = 'No Internet\nConnection';
  static const _message =
      'Please check your Wi-Fi or mobile data connection '
      'and try again to continue using Sherize.';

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
                                      LucideIcons.wifiOff,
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
                                onPressed: onOpenSettings,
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
                                child: const Text(
                                  'Open Settings',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Center(
                                child: TextButton(
                                  onPressed: checking ? null : onRetry,
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    disabledForegroundColor: Colors.white70,
                                    minimumSize: const Size(64, 44),
                                  ),
                                  child: Text(
                                    checking ? 'Checking...' : 'OK',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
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
