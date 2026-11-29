import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'firebase_options.dart';

import 'core/constants/constants.dart';
import 'core/theme/theme.dart';
import 'routes.dart';
import 'services/services.dart';
import 'services/security_service.dart';
import 'screens/settings/passcode_screen.dart';
import 'widgets/maintenance_overlay.dart';
import 'widgets/app_update_gate.dart';
import 'widgets/no_internet_gate.dart';

/// Application entry point.
///
/// Initialises Firebase, local storage, sets up the Provider tree, and
/// launches [MaterialApp] with the named-route system.
///
/// Wrapped in [ErrorLoggingService.runGuarded] to catch all uncaught errors
/// globally and persist them to Firestore for admin review.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

void main() {
  ErrorLoggingService.runGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    const useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
    await Firebase.initializeApp(
      options: useEmulators
          ? const FirebaseOptions(
              apiKey: 'demo-only',
              appId: '1:123456789:web:demo',
              messagingSenderId: '123456789',
              projectId: 'demo-sherize-workflow',
              authDomain: 'demo-sherize-workflow.firebaseapp.com',
              storageBucket: 'demo-sherize-workflow.appspot.com',
            )
          : DefaultFirebaseOptions.currentPlatform,
    );

    if (!useEmulators &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      // Attach Play Integrity attestations to supported Firebase requests.
      // Enforcement is enabled separately in the Firebase console after the
      // Play-distributed release has been monitored for valid traffic.
      try {
        await FirebaseAppCheck.instance
            .activate(providerAndroid: const AndroidPlayIntegrityProvider())
            .timeout(const Duration(seconds: 5));
      } catch (error) {
        // App Check can be temporarily unavailable during an offline launch.
        // Firebase retries token acquisition later; startup must still render.
        debugPrint('Firebase App Check activation deferred: $error');
      }
    }

    if (useEmulators) {
      await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
      FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8080);
      FirebaseFunctions.instance.useFunctionsEmulator('127.0.0.1', 5001);
      await FirebaseStorage.instance.useStorageEmulator('127.0.0.1', 9199);
    }

    // Lock to portrait orientation (mobile only)
    if (!kIsWeb) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);

      // Set system UI style
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarIconBrightness: Brightness.dark,
        ),
      );
    }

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

    await WidgetsBinding.instance.endOfFrame;
    if (!useEmulators) {
      unawaited(_initializeNotifications());
    }
  });
}

Future<void> _initializeNotifications() async {
  try {
    await NotificationService().initialize(navigatorKey: navigatorKey);
  } catch (e) {
    debugPrint('NotificationService init skipped: $e');
  }
}

class SherizeApp extends StatefulWidget {
  const SherizeApp({Key? key}) : super(key: key);

  @override
  State<SherizeApp> createState() => _SherizeAppState();
}

class _SherizeAppState extends State<SherizeApp> with WidgetsBindingObserver {
  NetworkConnectivityService? _network;
  bool _wasOnline = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Restore session/security first; remote configuration can wait one more
    // frame so it does not compete with initial rendering.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _network = context.read<NetworkConnectivityService>();
      _wasOnline = _network!.isOnline;
      _network!.addListener(_handleConnectivityChange);
      if (FirebaseAuth.instance.currentUser != null) {
        unawaited(_checkRestoredLocationSilently());
      }
      unawaited(context.read<AuthService>().init());
      unawaited(context.read<SecurityService>().init());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<PlatformSettingsService>().init();
        context.read<CreditConfigService>().init();
      });
    });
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
    if (state == AppLifecycleState.resumed) {
      unawaited(_network?.checkNow());
    }
    // Lock app when it goes into background or is minimized.
    // Excluding AppLifecycleState.inactive prevents locking on system notifications/drawers.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      context.read<SecurityService>().lockApp();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authInitialized =
        context.select<AuthService, bool>((service) => service.isInitialized);
    final routingState = context.select<
        AuthService,
        ({
          bool developer,
          bool authenticated,
          bool onboardingComplete,
          bool restoreFailed,
          bool admin,
          String? adminRole,
          String role,
        })>((service) => (
          developer: service.isDeveloper,
          authenticated: service.isAuthenticated,
          onboardingComplete: service.onboardingComplete,
          restoreFailed: service.sessionRestoreFailed,
          admin: service.isAdmin,
          adminRole: service.activeAdminRole,
          role: service.role,
        ));
    final isLocked =
        context.select<SecurityService, bool>((service) => service.isLocked);
    final maintenanceMode = context.select<PlatformSettingsService, bool>(
        (service) => service.maintenanceMode);
    final auth = context.read<AuthService>();

    return MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          themeMode: ThemeMode.light,
          navigatorKey: navigatorKey,
          scaffoldMessengerKey: scaffoldMessengerKey,
          // Show Splash until AuthService has completed its initial check.
          home: authInitialized
              ? _buildInitialScreen(auth, routingState)
              : const _SplashScreen(),
          routes: AppRoutes.routes,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          navigatorObservers: [AppRoutes.routeObserver],
          builder: (context, child) {
            // Only block if maintenance is ON, user is authenticated, and NOT a super_admin.
            final bool shouldBlock = maintenanceMode &&
                routingState.authenticated &&
                routingState.role != 'super_admin' &&
                !routingState.developer;

            return NoInternetGate(
              startupChild: const _SplashScreen(),
              child: AppUpdateGate(
                loadingChild: const _SplashScreen(),
                child: Stack(
                  children: [
                    if (child != null)
                      (shouldBlock ? const MaintenanceOverlay() : child),
                    if (isLocked)
                      HeroControllerScope.none(
                        child: Navigator(
                          onGenerateRoute: (_) => MaterialPageRoute<void>(
                            builder: (_) => PasscodeScreen(
                              mode: PasscodeMode.lock,
                              navigatorKey: navigatorKey,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
  }


  /// Returns the correct initial screen based on auth state.
  ///
  /// Priority:
  ///  1. Restored authenticated sessions go directly to their dashboard.
  ///  2. First-time unauthenticated users see onboarding.
  ///  3. Returning unauthenticated users go directly to login.
  Widget _buildInitialScreen(
    AuthService auth,
    ({
      bool developer,
      bool authenticated,
      bool onboardingComplete,
      bool restoreFailed,
      bool admin,
      String? adminRole,
      String role,
    }) routingState,
  ) {
    // Firebase Auth persists the session on device, so startup-authenticated
    // users are restored directly into their workspace.
    if (routingState.developer) {
      return const _RouteRedirect(route: AppRoutes.devDashboard);
    }
    if (routingState.authenticated) {
      if (routingState.restoreFailed) {
        return Scaffold(body: Center(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Unable to restore your workspace.'),
            TextButton(onPressed: auth.init, child: const Text('Retry')),
          ],
        )));
      }
      if (routingState.admin) {
        return _RouteRedirect(route: AppRoutes.adminDashboard,
            arguments: routingState.adminRole);
      }
      return const _RouteRedirect(route: AppRoutes.dashboard);
    }
    return _RouteRedirect(
      route: routingState.onboardingComplete
          ? AppRoutes.login
          : AppRoutes.onboarding,
    );
  }
}

/// Immediately navigates to the given named route after the first frame.
/// This avoids the MaterialApp home/initialRoute toggle issue.
class _RouteRedirect extends StatefulWidget {
  final String route;
  final Object? arguments;
  const _RouteRedirect({required this.route, this.arguments});

  @override
  State<_RouteRedirect> createState() => _RouteRedirectState();
}

class _RouteRedirectState extends State<_RouteRedirect> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).pushReplacementNamed(widget.route, arguments: widget.arguments);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return const _SplashScreen();
  }
}

/// Branded splash shown while startup and route resolution complete.
class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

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
