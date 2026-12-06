// import 'dart:async';

// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:flutter/foundation.dart'
//     show TargetPlatform, defaultTargetPlatform, kIsWeb;
// import 'package:provider/provider.dart';
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_app_check/firebase_app_check.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:cloud_functions/cloud_functions.dart';
// import 'package:firebase_storage/firebase_storage.dart';
// import 'firebase_options.dart';

// import 'core/constants/constants.dart';
// import 'core/theme/theme.dart';
// import 'routes.dart';
// import 'services/services.dart';
// import 'services/security_service.dart';
// import 'screens/splash_screen.dart';
// import 'screens/settings/passcode_screen.dart';
// import 'widgets/maintenance_overlay.dart';
// import 'widgets/app_update_gate.dart';
// import 'widgets/no_internet_gate.dart';

// /// Application entry point.
// ///
// /// Initialises Firebase, local storage, sets up the Provider tree, and
// /// launches [MaterialApp] with the named-route system.
// ///
// /// Wrapped in [ErrorLoggingService.runGuarded] to catch all uncaught errors
// /// globally and persist them to Firestore for admin review.
// final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
// final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

// void main() {
//   ErrorLoggingService.runGuarded(() async {
//     WidgetsFlutterBinding.ensureInitialized();

//     const useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
//     await Firebase.initializeApp(
//       options: useEmulators
//           ? const FirebaseOptions(
//               apiKey: 'demo-only',
//               appId: '1:123456789:web:demo',
//               messagingSenderId: '123456789',
//               projectId: 'demo-sherize-workflow',
//               authDomain: 'demo-sherize-workflow.firebaseapp.com',
//               storageBucket: 'demo-sherize-workflow.appspot.com',
//             )
//           : DefaultFirebaseOptions.currentPlatform,
//     );

//     if (!useEmulators &&
//         !kIsWeb &&
//         defaultTargetPlatform == TargetPlatform.android) {
//       // Attach Play Integrity attestations to supported Firebase requests.
//       // Enforcement is enabled separately in the Firebase console after the
//       // Play-distributed release has been monitored for valid traffic.
//       try {
//         await FirebaseAppCheck.instance
//             .activate(providerAndroid: const AndroidPlayIntegrityProvider())
//             .timeout(const Duration(seconds: 5));
//       } catch (error) {
//         // App Check can be temporarily unavailable during an offline launch.
//         // Firebase retries token acquisition later; startup must still render.
//         debugPrint('Firebase App Check activation deferred: $error');
//       }
//     }

//     if (useEmulators) {
//       await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
//       FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8080);
//       FirebaseFunctions.instance.useFunctionsEmulator('127.0.0.1', 5001);
//       await FirebaseStorage.instance.useStorageEmulator('127.0.0.1', 9199);
//     }

//     // Lock to portrait orientation (mobile only)
//     if (!kIsWeb) {
//       await SystemChrome.setPreferredOrientations([
//         DeviceOrientation.portraitUp,
//         DeviceOrientation.portraitDown,
//       ]);

//       // Set system UI style
//       SystemChrome.setSystemUIOverlayStyle(
//         const SystemUiOverlayStyle(
//           statusBarIconBrightness: Brightness.dark,
//         ),
//       );
//     }

//     runApp(
//       MultiProvider(
//         providers: [
//           ChangeNotifierProvider(create: (_) => AuthService()),
//           ChangeNotifierProvider(create: (_) => SecurityService()),
//           ChangeNotifierProvider(create: (_) => PlatformSettingsService()),
//           ChangeNotifierProvider(create: (_) => CreditConfigService()),
//           ChangeNotifierProvider(create: (_) => AttendanceLocationService()),
//           ChangeNotifierProvider(
//             create: (_) => NetworkConnectivityService()..start(),
//           ),
//           Provider(create: (_) => TaskService()),
//         ],
//         child: const SherizeApp(),
//       ),
//     );

//     await WidgetsBinding.instance.endOfFrame;
//     if (!useEmulators) {
//       unawaited(_initializeNotifications());
//     }
//   });
// }

// Future<void> _initializeNotifications() async {
//   try {
//     await NotificationService().initialize(navigatorKey: navigatorKey);
//   } catch (e) {
//     debugPrint('NotificationService init skipped: $e');
//   }
// }

// class SherizeApp extends StatefulWidget {
//   const SherizeApp({Key? key}) : super(key: key);

//   @override
//   State<SherizeApp> createState() => _SherizeAppState();
// }

// class _SherizeAppState extends State<SherizeApp> with WidgetsBindingObserver {
//   NetworkConnectivityService? _network;
//   bool _wasOnline = false;

//   @override
//   void initState() {
//     super.initState();
//     WidgetsBinding.instance.addObserver(this);
//     // Restore session/security first; remote configuration can wait one more
//     // frame so it does not compete with initial rendering.
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       _network = context.read<NetworkConnectivityService>();
//       _wasOnline = _network!.isOnline;
//       _network!.addListener(_handleConnectivityChange);
//       if (FirebaseAuth.instance.currentUser != null) {
//         unawaited(_checkRestoredLocationSilently());
//       }
//       unawaited(context.read<AuthService>().init());
//       unawaited(context.read<SecurityService>().init());
//       WidgetsBinding.instance.addPostFrameCallback((_) {
//         if (!mounted) return;
//         context.read<PlatformSettingsService>().init();
//         context.read<CreditConfigService>().init();
//       });
//     });
//   }

//   Future<void> _checkRestoredLocationSilently() async {
//     try {
//       await context.read<AttendanceLocationService>().checkReadiness();
//     } catch (error) {
//       debugPrint('Location readiness check deferred to dashboard: $error');
//     }
//   }

//   @override
//   void dispose() {
//     _network?.removeListener(_handleConnectivityChange);
//     WidgetsBinding.instance.removeObserver(this);
//     super.dispose();
//   }

//   void _handleConnectivityChange() {
//     final network = _network;
//     if (!mounted || network == null) return;
//     final isOnline = network.isOnline;
//     if (isOnline && !_wasOnline) {
//       final auth = context.read<AuthService>();
//       if (auth.sessionRestoreFailed) unawaited(auth.init());
//     }
//     _wasOnline = isOnline;
//   }

//   @override
//   void didChangeAppLifecycleState(AppLifecycleState state) {
//     if (state == AppLifecycleState.resumed) {
//       unawaited(_network?.checkNow());
//     }
//     // Lock app when it goes into background or is minimized.
//     // Excluding AppLifecycleState.inactive prevents locking on system notifications/drawers.
//     if (state == AppLifecycleState.paused ||
//         state == AppLifecycleState.hidden ||
//         state == AppLifecycleState.detached) {
//       context.read<SecurityService>().lockApp();
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final authInitialized =
//         context.select<AuthService, bool>((service) => service.isInitialized);
//     final routingState = context.select<
//         AuthService,
//         ({
//           bool authenticated,
//           bool onboardingComplete,
//           bool restoreFailed,
//           bool admin,
//           String? adminRole,
//           String role,
//         })>((service) => (
//           authenticated: service.isAuthenticated,
//           onboardingComplete: service.onboardingComplete,
//           restoreFailed: service.sessionRestoreFailed,
//           admin: service.isAdmin,
//           adminRole: service.activeAdminRole,
//           role: service.role,
//         ));
//     final isLocked =
//         context.select<SecurityService, bool>((service) => service.isLocked);
//     final maintenanceMode = context.select<PlatformSettingsService, bool>(
//         (service) => service.maintenanceMode);
//     final auth = context.read<AuthService>();

//     return MaterialApp(
//           title: AppConstants.appName,
//           debugShowCheckedModeBanner: false,
//           theme: AppTheme.light,
//           themeMode: ThemeMode.light,
//           navigatorKey: navigatorKey,
//           scaffoldMessengerKey: scaffoldMessengerKey,
//           // Show Splash until AuthService has completed its initial check.
//           home: authInitialized
//               ? _buildInitialScreen(auth, routingState)
//               : const SplashScreen(),
//           routes: AppRoutes.routes,
//           onGenerateRoute: AppRoutes.onGenerateRoute,
//           navigatorObservers: [AppRoutes.routeObserver],
//           builder: (context, child) {
//             // Only block if maintenance is ON, user is authenticated, and NOT a super_admin.
//             final bool shouldBlock = maintenanceMode &&
//                 routingState.authenticated &&
//                 routingState.role != 'super_admin';

//             return NoInternetGate(
//               startupChild: const SplashScreen(),
//               child: AppUpdateGate(
//                 loadingChild: const SplashScreen(),
//                 child: Stack(
//                   children: [
//                     if (child != null)
//                       (shouldBlock ? const MaintenanceOverlay() : child),
//                     if (isLocked)
//                       HeroControllerScope.none(
//                         child: Navigator(
//                           onGenerateRoute: (_) => MaterialPageRoute<void>(
//                             builder: (_) => PasscodeScreen(
//                               mode: PasscodeMode.lock,
//                               navigatorKey: navigatorKey,
//                             ),
//                           ),
//                         ),
//                       ),
//                   ],
//                 ),
//               ),
//             );
//           },
//         );
//   }


//   /// Returns the correct initial screen based on auth state.
//   ///
//   /// Priority:
//   ///  1. Restored authenticated sessions go directly to their dashboard.
//   ///  2. First-time unauthenticated users see onboarding.
//   ///  3. Returning unauthenticated users go directly to login.
//   Widget _buildInitialScreen(
//     AuthService auth,
//     ({
//       bool authenticated,
//       bool onboardingComplete,
//       bool restoreFailed,
//       bool admin,
//       String? adminRole,
//       String role,
//     }) routingState,
//   ) {
//     // Firebase Auth persists the session on device, so startup-authenticated
//     // users are restored directly into their workspace.
//     if (routingState.authenticated) {
//       if (routingState.restoreFailed) {
//         return Scaffold(body: Center(child: Column(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             const Text('Unable to restore your workspace.'),
//             TextButton(onPressed: auth.init, child: const Text('Retry')),
//           ],
//         )));
//       }
//       if (routingState.admin) {
//         return _RouteRedirect(route: AppRoutes.adminDashboard,
//             arguments: routingState.adminRole);
//       }
//       return const _RouteRedirect(route: AppRoutes.dashboard);
//     }
//     return _RouteRedirect(
//       route: routingState.onboardingComplete
//           ? AppRoutes.login
//           : AppRoutes.onboarding,
//     );
//   }
// }

// /// Immediately navigates to the given named route after the first frame.
// /// This avoids the MaterialApp home/initialRoute toggle issue.
// class _RouteRedirect extends StatefulWidget {
//   final String route;
//   final Object? arguments;
//   const _RouteRedirect({required this.route, this.arguments});

//   @override
//   State<_RouteRedirect> createState() => _RouteRedirectState();
// }

// class _RouteRedirectState extends State<_RouteRedirect> {
//   @override
//   void initState() {
//     super.initState();
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (mounted) {
//         Navigator.of(context).pushReplacementNamed(widget.route, arguments: widget.arguments);
//       }
//     });
//   }

//   @override
//   Widget build(BuildContext context) {
//     return const SplashScreen();
//   }
// }


import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/constants/constants.dart';
import 'core/theme/theme.dart';
import 'firebase_options.dart';
import 'routes.dart';
import 'screens/settings/passcode_screen.dart';
import 'screens/splash_screen.dart';
import 'services/security_service.dart';
import 'services/services.dart';
import 'widgets/app_update_gate.dart';
import 'widgets/maintenance_overlay.dart';

/// Global keys used for navigation and snackbars outside the widget tree.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Set via `--dart-define=USE_FIREBASE_EMULATORS=true`.
const bool _useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
const String _emulatorHost = '127.0.0.1';

const FirebaseOptions _emulatorOptions = FirebaseOptions(
  apiKey: 'demo-only',
  appId: '1:123456789:web:demo',
  messagingSenderId: '123456789',
  projectId: 'demo-sherize-workflow',
  authDomain: 'demo-sherize-workflow.firebaseapp.com',
  storageBucket: 'demo-sherize-workflow.appspot.com',
);

/// App entry point. All uncaught errors are captured by [ErrorLoggingService].
void main() {
  ErrorLoggingService.runGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    await Firebase.initializeApp(
      options: _useEmulators
          ? _emulatorOptions
          : DefaultFirebaseOptions.currentPlatform,
    );

    if (_useEmulators) {
      await _connectEmulators();
    } else {
      await _activateAppCheck();
    }

    await _configureSystemUi();

    runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthService()),
          ChangeNotifierProvider(create: (_) => SecurityService()),
          ChangeNotifierProvider(create: (_) => PlatformSettingsService()),
          ChangeNotifierProvider(create: (_) => CreditConfigService()),
          ChangeNotifierProvider(create: (_) => AttendanceLocationService()),
          ChangeNotifierProvider(
            create: (_) => NetworkConnectivityService()..start(),
          ),
          Provider(create: (_) => TaskService()),
        ],
        child: const SherizeApp(),
      ),
    );

    // Notifications start after the first frame so they don't delay rendering.
    await WidgetsBinding.instance.endOfFrame;
    if (!_useEmulators) unawaited(_initializeNotifications());
  });
}

/// Play Integrity attestation (Android only). Failure must never block startup.
Future<void> _activateAppCheck() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await FirebaseAppCheck.instance
        .activate(providerAndroid: const AndroidPlayIntegrityProvider())
        .timeout(const Duration(seconds: 5));
  } catch (error) {
    // Firebase retries token acquisition later (e.g. offline launch).
    debugPrint('Firebase App Check activation deferred: $error');
  }
}

Future<void> _connectEmulators() async {
  await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
  FirebaseFunctions.instance.useFunctionsEmulator(_emulatorHost, 5001);
  await FirebaseStorage.instance.useStorageEmulator(_emulatorHost, 9199);
}

/// Portrait lock + status bar style (mobile only).
Future<void> _configureSystemUi() async {
  if (kIsWeb) return;
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(statusBarIconBrightness: Brightness.dark),
  );
}

Future<void> _initializeNotifications() async {
  try {
    await NotificationService().initialize(navigatorKey: navigatorKey);
  } catch (e) {
    debugPrint('NotificationService init skipped: $e');
  }
}

/// Snapshot of the auth fields that decide the initial route.
/// Records compare by value, so `select` only rebuilds when one changes.
typedef _RoutingState = ({
  bool initialized,
  bool authenticated,
  bool onboardingComplete,
  bool restoreFailed,
  bool admin,
  String? adminRole,
  String role,
});

class SherizeApp extends StatefulWidget {
  const SherizeApp({super.key});

  @override
  State<SherizeApp> createState() => _SherizeAppState();
}

class _SherizeAppState extends State<SherizeApp> with WidgetsBindingObserver {
  NetworkConnectivityService? _network;
  late final NavigatorObserver _destinationObserver;
  bool _wasOnline = false;
  bool _hasReachedDestination = false;

  @override
  void initState() {
    super.initState();
    _destinationObserver = _DestinationObserver(_handleDestinationChanged);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onFirstFrame());
  }

  /// Restores session/security and starts the maintenance check. Other remote
  /// configuration waits one more frame so it doesn't compete with rendering.
  void _onFirstFrame() {
    if (!mounted) return;

    final network = context.read<NetworkConnectivityService>();
    _network = network;
    _wasOnline = network.isOnline;
    network.addListener(_handleConnectivityChange);

    if (FirebaseAuth.instance.currentUser != null) {
      unawaited(_checkRestoredLocationSilently());
    }
    unawaited(context.read<AuthService>().init());
    unawaited(context.read<SecurityService>().init());
    context.read<PlatformSettingsService>().init();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CreditConfigService>().init();
    });
  }

  void _handleDestinationChanged(bool hasReachedDestination) {
    if (!mounted || _hasReachedDestination == hasReachedDestination) return;
    setState(() => _hasReachedDestination = hasReachedDestination);
  }

  Future<void> _checkRestoredLocationSilently() async {
    try {
      await context.read<AttendanceLocationService>().checkReadiness();
    } catch (error) {
      debugPrint('Location readiness check deferred to dashboard: $error');
    }
  }

  @override
  void dispose() {
    _network?.removeListener(_handleConnectivityChange);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Retries a failed session restore when the device comes back online.
  void _handleConnectivityChange() {
    final network = _network;
    if (!mounted || network == null) return;

    final isOnline = network.isOnline;
    if (isOnline && !_wasOnline) {
      final auth = context.read<AuthService>();
      if (auth.sessionRestoreFailed) unawaited(auth.init());
    }
    _wasOnline = isOnline;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_network?.checkNow());
      // `inactive` is excluded so notification shades/system dialogs don't lock.
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        context.read<SecurityService>().lockApp();
      case AppLifecycleState.inactive:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final routing = context.select<AuthService, _RoutingState>(
      (s) => (
        initialized: s.isInitialized,
        authenticated: s.isAuthenticated,
        onboardingComplete: s.onboardingComplete,
        restoreFailed: s.sessionRestoreFailed,
        admin: s.isAdmin,
        adminRole: s.activeAdminRole,
        role: s.role,
      ),
    );
    final isLocked = context.select<SecurityService, bool>((s) => s.isLocked);
    final maintenance = context.select<PlatformSettingsService,
        ({bool isChecking, bool isEnabled})>(
      (s) => (
        isChecking: s.isCheckingMaintenanceStatus,
        isEnabled: s.maintenanceMode,
      ),
    );

    // Maintenance blocks authenticated users except super admins.
    final shouldBlock = maintenance.isEnabled &&
        routing.authenticated &&
        _hasReachedDestination &&
        routing.role != 'super_admin';

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: scaffoldMessengerKey,
      // Splash stays until AuthService finishes its initial check.
      home: routing.initialized
          ? _buildInitialScreen(routing)
          : const SplashScreen(),
      routes: AppRoutes.routes,
      onGenerateRoute: AppRoutes.onGenerateRoute,
      navigatorObservers: [AppRoutes.routeObserver, _destinationObserver],
      builder: (context, child) {
        final workspace = AppUpdateGate(
          loadingChild: const SplashScreen(),
          child: Stack(
            children: [
              if (child != null)
                ExcludeFocus(
                  excluding: shouldBlock,
                  child: ExcludeSemantics(
                    excluding: shouldBlock,
                    child: IgnorePointer(
                      ignoring: shouldBlock,
                      child: child,
                    ),
                  ),
                ),
              if (shouldBlock)
                MaintenanceOverlay(
                  isChecking: maintenance.isChecking,
                  onCheckStatus: () => context
                      .read<PlatformSettingsService>()
                      .checkNow(),
                ),
              if (isLocked) const _LockOverlay(),
            ],
          ),
        );
        return workspace;
      },
    );
  }

  /// Picks the first screen:
  ///  1. Restored session → admin or user dashboard (or retry on failure).
  ///  2. Signed out → onboarding (first launch) or login.
  Widget _buildInitialScreen(_RoutingState routing) {
    if (routing.authenticated) {
      if (routing.restoreFailed) return const _RestoreFailedScreen();
      if (routing.admin) {
        return _RouteRedirect(
          route: AppRoutes.adminDashboard,
          arguments: routing.adminRole,
        );
      }
      return const _RouteRedirect(route: AppRoutes.dashboard);
    }
    return _RouteRedirect(
      route: routing.onboardingComplete ? AppRoutes.login : AppRoutes.onboarding,
    );
  }
}

class _DestinationObserver extends NavigatorObserver {
  _DestinationObserver(this.onChanged);

  final ValueChanged<bool> onChanged;

  void _report(Route<dynamic>? route) {
    final hasReachedDestination =
        route != null && route.settings.name != Navigator.defaultRouteName;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      onChanged(hasReachedDestination);
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _report(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _report(newRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _report(previousRoute);
  }
}

/// Passcode lock drawn above the whole app in its own navigator.
class _LockOverlay extends StatelessWidget {
  const _LockOverlay();

  @override
  Widget build(BuildContext context) {
    return HeroControllerScope.none(
      child: Navigator(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => PasscodeScreen(
            mode: PasscodeMode.lock,
            navigatorKey: navigatorKey,
          ),
        ),
      ),
    );
  }
}

/// Shown when a persisted session exists but its data couldn't be loaded.
class _RestoreFailedScreen extends StatelessWidget {
  const _RestoreFailedScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Unable to restore your workspace.'),
            TextButton(
              onPressed: context.read<AuthService>().init,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Replaces itself with [route] after the first frame
/// (avoids MaterialApp's home/initialRoute toggle issue).
class _RouteRedirect extends StatefulWidget {
  const _RouteRedirect({required this.route, this.arguments});

  final String route;
  final Object? arguments;

  @override
  State<_RouteRedirect> createState() => _RouteRedirectState();
}

class _RouteRedirectState extends State<_RouteRedirect> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context)
          .pushReplacementNamed(widget.route, arguments: widget.arguments);
    });
  }

  @override
  Widget build(BuildContext context) => const SplashScreen();
}
