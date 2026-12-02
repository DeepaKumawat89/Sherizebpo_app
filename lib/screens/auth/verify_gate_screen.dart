import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants/constants.dart';
import '../../routes.dart';
import '../../services/network_connectivity_service.dart';
import '../../services/verification_service.dart';

/// Central post-login checkpoint.
///
/// Shown right after OTP success (and after Google Sign-In for first-time
/// users). Reads Firestore verification flags and routes:
///
///   email verified + setup complete → /dashboard
///   otherwise                       → /email
///   not signed in                   → /login
class VerifyGateScreen extends StatefulWidget {
  const VerifyGateScreen({super.key});

  @override
  State<VerifyGateScreen> createState() => _VerifyGateScreenState();
}

class _VerifyGateScreenState extends State<VerifyGateScreen> {
  static const String _errorMessage =
      'Could not verify account status. Tap retry.';

  final VerificationService _verificationService = VerificationService();

  String? _error;
  bool _wasOffline = false;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runGate());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isOffline = context.watch<NetworkConnectivityService>().isOffline;

    // Retry automatically once connectivity returns after a failure.
    if (_wasOffline && !isOffline && _error != null && !_running) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _runGate());
    }
    _wasOffline = isOffline;
  }

  void _goTo(String route) {
    Navigator.pushNamedAndRemoveUntil(context, route, (_) => false);
  }

  Future<void> _runGate() async {
    if (_running || !mounted) return;
    _running = true;
    if (_error != null) setState(() => _error = null);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        _goTo(AppRoutes.login);
        return;
      }

      final status = await _verificationService.getStatus(user.uid);
      if (!mounted) return;

      final isComplete = status.emailVerified && status.accountSetupComplete;
      _goTo(isComplete ? AppRoutes.dashboard : AppRoutes.email);
    } catch (_) {
      if (mounted) setState(() => _error = _errorMessage);
    } finally {
      _running = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: _error != null
              ? _ErrorView(message: _error!, onRetry: _runGate)
              : const _LoadingView(),
        ),
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: AppSizes.lg),
        Text(
          'Checking your account…',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSizes.screenPaddingH),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.alertCircle, color: AppColors.error, size: 48),
          const SizedBox(height: AppSizes.lg),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSizes.xl),
          ElevatedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}