import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants/constants.dart';
import '../../routes.dart';
import '../../services/auth_service.dart';
import '../jobs/job_banner_popup.dart';
import '../jobs/public_jobs_screen.dart';

// ─── Palette (unchanged) ─────────────────────────────────────────────────────
const Color _headerIndigo = Color(0xFF6366F1);
const Color _deepIndigo = Color(0xFF3C2FE3);
const Color _indigo = Color(0xFF4638E5);
const Color _blueViolet = Color(0xFF5144E7);
const Color _violet = Color(0xFF675BE9);
const Color _lavender = Color(0xFF9B91F0);

const String _logoAsset = 'assets/images/sherize_logo.png';

const LinearGradient _indigoGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_headerIndigo, _indigo, _deepIndigo],
);

/// Admin Login Screen.
///
/// Authenticates admin users via email + password (Firebase Auth),
/// validates Firestore role == 'admin', and navigates to the role picker.
class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;
  Timer? _jobPopupTimer;
  bool _jobPopupShown = false;

  // ─── Lifecycle & logic (behaviour unchanged) ──────────────────────────────

  @override
  void initState() {
    super.initState();
    _scheduleJobPopup();
  }

  void _scheduleJobPopup([Duration delay = const Duration(seconds: 5)]) {
    _jobPopupTimer?.cancel();
    _jobPopupTimer = Timer(delay, () {
      if (!mounted ||
          _jobPopupShown ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (_isLoading) {
        _scheduleJobPopup(const Duration(seconds: 1));
        return;
      }
      _jobPopupShown = true;
      unawaited(_showJobPopup());
    });
  }

  Future<void> _showJobPopup() async {
    if (!mounted) return;
    final selectedJob = await showJobBannerPopup(context);
    if (!mounted || selectedJob == null) return;
    await showPublicJobApplicationSheet(
      context,
      jobId: selectedJob.id,
      jobTitle: selectedJob.title,
    );
  }

  @override
  void dispose() {
    _jobPopupTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    // Clear previous error
    setState(() => _errorMessage = null);

    // Validate form
    if (!_formKey.currentState!.validate()) return;

    // Prevent double-tap
    if (_isLoading) return;

    setState(() => _isLoading = true);

    final authService = Provider.of<AuthService>(context, listen: false);
    final result = await authService.adminLogin(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) return;

    if (result == null) {
      // Success — go to the role picker and clear the stack.
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.adminRoleSelect,
        (route) => false,
      );
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = result;
      });
    }
  }

  void _backToLogin() =>
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppColors.surface,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 760;
          final compact = constraints.maxWidth < 360;

          if (!wide) {
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.dark,
              child: SafeArea(child: _buildFormPane(compact: compact)),
            );
          }

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: Row(
              children: [
                const Expanded(flex: 5, child: _BrandPanel()),
                Expanded(
                  flex: 6,
                  child: SafeArea(
                    left: false,
                    child: _buildFormPane(compact: false),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// White, card-free column: heading → form → back link → notice.
  Widget _buildFormPane({required bool compact}) {
    final textTheme = Theme.of(context).textTheme;
    final hPad = compact ? AppSizes.base : AppSizes.screenPaddingH;

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(hPad, AppSizes.lg, hPad, AppSizes.lg),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - AppSizes.lg * 2)
                .clamp(0.0, double.infinity)
                .toDouble(),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: _IconChip(icon: LucideIcons.shieldCheck),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Admin Login',
                    style: textTheme.headlineMedium?.copyWith(
                      color: AppColors.textDark,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sign in to access the admin panel',
                    style: textTheme.bodyLarge?.copyWith(
                      color: AppColors.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 32),
                  _buildForm(),
                  const SizedBox(height: 20),
                  Center(
                    child: TextButton.icon(
                      onPressed: _isLoading ? null : _backToLogin,
                      icon: const Icon(LucideIcons.arrowLeft, size: 16),
                      label: const Text('Back to Login'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        foregroundColor: _deepIndigo,
                        textStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Divider(color: AppColors.borderLight, height: 1),
                  const SizedBox(height: 16),
                  const _AuthorizedNotice(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            child: _errorMessage == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: _ErrorMessage(message: _errorMessage!),
                  ),
          ),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            style: _fieldTextStyle,
            decoration: _fieldDecoration(
              label: 'Email address',
              icon: LucideIcons.mail,
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _handleLogin(),
            style: _fieldTextStyle,
            decoration: _fieldDecoration(
              label: 'Password',
              hint: '••••••••',
              icon: LucideIcons.lock,
            ).copyWith(
              suffixIcon: IconButton(
                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                  size: 20,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
          _PrimaryButton(
            label: 'Login as Admin',
            loading: _isLoading,
            onPressed: _isLoading ? null : _handleLogin,
          ),
        ],
      ),
    );
  }

  // ─── Field styling ────────────────────────────────────────────────────────

  static const TextStyle _fieldTextStyle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.textDark,
  );

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        borderSide: BorderSide(color: color, width: width),
      );

  static InputDecoration _fieldDecoration({
    required String label,
    required IconData icon,
    String? hint,
  }) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.textPlaceholder),
        labelStyle: const TextStyle(
          color: AppColors.textLabel,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: const TextStyle(
          color: _deepIndigo,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 14, right: 10),
          child: Icon(icon, size: 19, color: _headerIndigo),
        ),
        prefixIconConstraints:
            const BoxConstraints(minWidth: 44, minHeight: 44),
        filled: true,
        fillColor: _lavender.withValues(alpha: 0.08),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        border: _border(Colors.transparent),
        enabledBorder: _border(Colors.transparent),
        disabledBorder: _border(Colors.transparent),
        focusedBorder: _border(_deepIndigo, 1.6),
        errorBorder: _border(AppColors.error),
        focusedErrorBorder: _border(AppColors.error, 1.6),
      );
}

// ─── Presentational widgets ───────────────────────────────────────────────────

class _IconChip extends StatelessWidget {
  const _IconChip({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: _lavender.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(icon, size: 26, color: _deepIndigo),
      ),
    );
  }
}

class _AuthorizedNotice extends StatelessWidget {
  const _AuthorizedNotice();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(LucideIcons.shieldCheck, size: 14, color: AppColors.textMuted),
        SizedBox(width: 6),
        Text(
          'Authorized personnel only',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// Full-height indigo panel with the logo, shown beside the form on wide
/// screens only. The logo is hidden entirely if it fails to load.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: const BoxDecoration(gradient: _indigoGradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned(
            top: -100,
            right: -80,
            child: _SoftCircle(size: 280, alpha: 0.08),
          ),
          const Positioned(
            bottom: -120,
            left: -60,
            child: _SoftCircle(size: 300, alpha: 0.06),
          ),
          SafeArea(
            right: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.xxl),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Image.asset(
                    _logoAsset,
                    width: 180,
                    height: 180,
                    fit: BoxFit.contain,
                    semanticLabel: 'Sherize',
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: AppSizes.lg),
                  Text(
                    'Admin Panel',
                    style: textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Manage your Sherize workspace securely.',
                    style: textTheme.bodyLarge?.copyWith(
                      color: Colors.white.withValues(alpha: 0.84),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SoftCircle extends StatelessWidget {
  const _SoftCircle({required this.size, required this.alpha});

  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: alpha),
        ),
      ),
    );
  }
}

class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.06),
          border: const Border(
            left: BorderSide(color: AppColors.error, width: 3),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(
                LucideIcons.alertCircle,
                size: 18,
                color: AppColors.errorDark,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: AppColors.errorDark,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final alpha = loading ? 0.6 : 1.0;
    final radius = BorderRadius.circular(AppSizes.radiusLg);

    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: AppSizes.buttonHeightLg,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _deepIndigo.withValues(alpha: alpha),
              _blueViolet.withValues(alpha: alpha),
              _violet.withValues(alpha: alpha),
            ],
          ),
          borderRadius: radius,
          boxShadow: loading
              ? const []
              : [
                  BoxShadow(
                    color: _deepIndigo.withValues(alpha: 0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPressed,
            borderRadius: radius,
            splashColor: Colors.white.withValues(alpha: 0.12),
            highlightColor: Colors.white.withValues(alpha: 0.06),
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: loading
                    ? const SizedBox(
                        key: ValueKey('loading'),
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                          semanticsLabel: 'Signing in',
                        ),
                      )
                    : Row(
                        key: const ValueKey('label'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}