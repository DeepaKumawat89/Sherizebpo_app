
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants/constants.dart';
import '../../routes.dart';
import '../../services/auth_service.dart';
import '../jobs/job_banner_popup.dart';
import '../jobs/public_jobs_screen.dart';
import 'otp_screen.dart';

// ─── Palette ─────────────────────────────────────────────────────────────────
const Color _headerIndigo = Color(0xFF6366F1);
const Color _deepIndigo = Color(0xFF3C2FE3);
const Color _indigo = Color(0xFF4638E5);
const Color _blueViolet = Color(0xFF5144E7);
const Color _violet = Color(0xFF675BE9);
const Color _lavender = Color(0xFF9B91F0);

const LinearGradient _indigoGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_headerIndigo, _indigo, _deepIndigo],
);

// ─── Constants ───────────────────────────────────────────────────────────────
const String _logoAsset = 'assets/images/sherize_logo.png';
const String _title = 'Register with mobile number';
const String _subtitle =
    'Enter your mobile number to receive a verification code.';

const double _wideBreakpoint = 760;
const double _compactBreakpoint = 360;
const double _maxFormWidth = 420;
const Duration _popupDelay = Duration(seconds: 5);
const Duration _popupRetryDelay = Duration(seconds: 1);

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  static final RegExp _phonePattern = RegExp(r'^[6-9]\d{9}$');

  final _formKey = GlobalKey<FormState>();
  final _phoneCtrl = TextEditingController();

  bool _loading = false;
  bool _jobPopupShown = false;
  String? _error;
  Timer? _jobPopupTimer;

  bool get _isCurrentRoute => ModalRoute.of(context)?.isCurrent == true;

  // ─── Lifecycle ────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _scheduleJobPopup();
  }

  @override
  void dispose() {
    _jobPopupTimer?.cancel();
    _phoneCtrl.dispose();
    super.dispose();
  }

  // ─── Job popup ────────────────────────────────────────────────────────────

  void _scheduleJobPopup([Duration delay = _popupDelay]) {
    _jobPopupTimer?.cancel();
    _jobPopupTimer = Timer(delay, () {
      if (!mounted || _jobPopupShown || !_isCurrentRoute) return;
      if (_loading) {
        _scheduleJobPopup(_popupRetryDelay);
        return;
      }
      _jobPopupShown = true;
      unawaited(_showJobPopup());
    });
  }

  Future<void> _showJobPopup() async {
    if (!mounted) return;
    final job = await showJobBannerPopup(context);
    if (!mounted || job == null) return;
    await showPublicJobApplicationSheet(
      context,
      jobId: job.id,
      jobTitle: job.title,
    );
  }

  // ─── OTP flow ─────────────────────────────────────────────────────────────

  Future<void> _sendOtp() async {
    if (_loading || !_formKey.currentState!.validate()) return;

    final auth = context.read<AuthService>();
    final phone = '+91${_phoneCtrl.text.trim()}';
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _loading = true;
    });

    try {
      await auth.sendOtp(
        phone,
        onVerified: _onVerified,
        onCodeSent: (verificationId) => _onCodeSent(phone, verificationId),
        onError: (error) => _setFailure(error),
      );
    } catch (_) {
      _setFailure('Failed to send OTP. Please try again.');
    }
  }

  void _onVerified() {
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.verifyGate,
      (_) => false,
    );
  }

  void _onCodeSent(String phone, String verificationId) {
    if (!mounted) return;
    setState(() => _loading = false);
    if (!_isCurrentRoute) return;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSizes.radiusXxl),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.9,
        child: OtpScreen(
          phone: phone,
          verificationId: verificationId,
          embedded: true,
        ),
      ),
    );
  }

  void _setFailure(String message) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = message;
    });
  }

  // ─── Navigation ───────────────────────────────────────────────────────────

  void _returnToLogin() =>
      Navigator.pushReplacementNamed(context, AppRoutes.login);

  void _openJobPortal() =>
      Navigator.of(context).pushReplacementNamed(AppRoutes.publicJobs);

  void _openAdminLogin() => Navigator.pushNamed(context, AppRoutes.adminLogin);

  static String? _validatePhone(String? value) =>
      _phonePattern.hasMatch(value?.trim() ?? '')
          ? null
          : 'Enter a valid 10-digit mobile number';

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: Navigator.of(context).canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _returnToLogin();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: AppColors.surface,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= _wideBreakpoint;
            final compact = constraints.maxWidth < _compactBreakpoint;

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
      ),
    );
  }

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
            minHeight: math.max(0.0, constraints.maxHeight - AppSizes.lg * 2),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxFormWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: _IconChip(icon: LucideIcons.smartphone),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    _title,
                    style: textTheme.headlineMedium?.copyWith(
                      color: AppColors.textDark,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _subtitle,
                    style: textTheme.bodyLarge?.copyWith(
                      color: AppColors.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 32),
                  _buildForm(),
                  const SizedBox(height: 24),
                  _buildFooter(),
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
          TextFormField(
            key: const ValueKey('signup-phone'),
            controller: _phoneCtrl,
            enabled: !_loading,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 10,
            style: _fieldTextStyle,
            decoration: _phoneDecoration,
            validator: _validatePhone,
            onFieldSubmitted: (_) => _sendOtp(),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            child: _error == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: _ErrorMessage(message: _error!),
                  ),
          ),
          const SizedBox(height: 28),
          _PrimaryButton(
            label: 'Send OTP',
            loadingLabel: 'Sending OTP',
            loading: _loading,
            onPressed: _loading ? null : _sendOtp,
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Already have an account?',
              style: TextStyle(color: AppColors.textMuted, fontSize: 14),
            ),
            TextButton.icon(
              onPressed: _loading ? null : _returnToLogin,
              icon: const Icon(LucideIcons.mail, size: 16),
              label: const Text('Login with email'),
              style: _loginLinkStyle,
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(color: AppColors.borderLight, height: 1),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            TextButton.icon(
              onPressed: _loading ? null : _openJobPortal,
              icon: const Icon(LucideIcons.briefcase, size: 16),
              label: const Text('Job Portal'),
              style: _mutedLinkStyle,
            ),
            TextButton.icon(
              onPressed: _loading ? null : _openAdminLogin,
              icon: const Icon(LucideIcons.shieldCheck, size: 16),
              label: const Text('Admin Login'),
              style: _mutedLinkStyle,
            ),
          ],
        ),
      ],
    );
  }

  // ─── Styles ───────────────────────────────────────────────────────────────

  static final ButtonStyle _mutedLinkStyle = TextButton.styleFrom(
    minimumSize: const Size(0, 44),
    foregroundColor: AppColors.textMuted,
    textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
  );

  static final ButtonStyle _loginLinkStyle = TextButton.styleFrom(
    minimumSize: const Size(0, 44),
    foregroundColor: _deepIndigo,
    textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
  );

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

  static final InputDecoration _phoneDecoration = InputDecoration(
    labelText: 'Mobile number',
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
    prefixIcon: const Padding(
      padding: EdgeInsets.only(left: 14, right: 10),
      child: Icon(LucideIcons.phone, size: 19, color: _headerIndigo),
    ),
    prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    prefixText: '+91 ',
    prefixStyle: _fieldTextStyle,
    counterText: '',
    filled: true,
    fillColor: _lavender.withValues(alpha: 0.08),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    errorMaxLines: 3,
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

/// Wide-screen side panel. The logo is hidden if it fails to load.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return RepaintBoundary(
      child: DecoratedBox(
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
                      'Join Sherize',
                      style: textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Verify your mobile number to get started.',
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
    required this.loadingLabel,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final String loadingLabel;
  final bool loading;
  final VoidCallback? onPressed;

  static const TextStyle _labelStyle = TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.2,
  );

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
                    ? SizedBox(
                        key: const ValueKey('loading'),
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                          semanticsLabel: loadingLabel,
                        ),
                      )
                    : Row(
                        key: const ValueKey('label'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(label, style: _labelStyle),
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