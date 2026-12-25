import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants/constants.dart';
import '../../routes.dart';
import '../../services/auth_service.dart';
import '../jobs/job_banner_popup.dart';
import '../jobs/public_jobs_screen.dart';
import 'auth_field_border_error.dart';
import 'otp_screen.dart';

// ─── Palette ─────────────────────────────────────────────────────────────────
const Color _topIndigo = Color(0xFF6366F1);
const Color _deepIndigo = Color(0xFF3C2FE3);
const Color _indigo = Color(0xFF4638E5);
const Color _blueViolet = Color(0xFF5144E7);
const Color _violet = Color(0xFF675BE9);
const Color _lavender = Color(0xFF9B91F0);
const Color _inputBorder = Color(0xFFE3E0F5);

const LinearGradient _heroGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [_topIndigo, _indigo, _deepIndigo],
);

// ─── Constants ───────────────────────────────────────────────────────────────
const String _illustrationAsset = 'assets/images/signup_illustration.svg';
const String _title = 'Register with mobile number';
const String _subtitle =
    'Enter your mobile number to receive a verification code.';
const String _helper = "We'll send a 6-digit verification code via SMS";

const double _maxContentWidth = 480;
const double _compactBreakpoint = 360;
const double _curveDepth = 20;
const double _shortScreenHeight = 480;
const double _maxIllustrationHeight = 112;
const double _minIllustrationHeight = 64;
const Duration _popupDelay = Duration(seconds: 5);
const Duration _popupRetryDelay = Duration(seconds: 1);

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  static final RegExp _phonePattern = RegExp(r'^[6-9]\d{9}$');
  static final TextInputFormatter _phoneFormatter = _IndianMobileFormatter();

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

  static String? _validatePhone(String? value) {
    final phone = value?.trim() ?? '';
    if (phone.isEmpty) return 'Enter your mobile number';
    if (phone.length != 10) return 'Mobile number must be 10 digits';
    if (!_phonePattern.hasMatch(phone)) {
      return 'Must start with 6, 7, 8 or 9';
    }
    return null;
  }

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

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
        body: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < _compactBreakpoint;
              final hPad = compact ? AppSizes.base : AppSizes.screenPaddingH;

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: ColoredBox(
                        color: Colors.white,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Hero(
                              title: _title,
                              subtitle: _subtitle,
                              compact: compact,
                            ),
                            SafeArea(
                              top: false,
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  hPad,
                                  AppSizes.lg,
                                  hPad,
                                  AppSizes.lg,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildForm(),
                                    const SizedBox(height: 28),
                                    _buildFooter(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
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
          const Padding(
            padding: EdgeInsets.only(left: 16, bottom: 8),
            child: Text(
              'Mobile number',
              style: TextStyle(
                color: AppColors.textDark,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          AuthFieldBorderError(
            key: const ValueKey('signup-phone'),
            validator: _validatePhone,
            builder: (context, fieldKey, validator, clearFieldError) =>
                TextFormField(
              key: fieldKey,
              controller: _phoneCtrl,
              enabled: !_loading,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              inputFormatters: [_phoneFormatter],
              // Keeps the Send OTP button in view above the keyboard.
              scrollPadding: const EdgeInsets.only(bottom: 120),
              onChanged: (value) {
                clearFieldError();
                _clearError(value);
              },
              maxLength: 10,
              style: _fieldTextStyle,
              decoration: _phoneDecoration,
              validator: validator,
              onFieldSubmitted: (_) => _sendOtp(),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 16, top: 6),
            child: Text(
              _helper,
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            child: _error == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _ErrorMessage(message: _error!),
                  ),
          ),
          const SizedBox(height: 20),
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
        const Text(
          'Already have an account?',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textMuted, fontSize: 14),
        ),
        const SizedBox(height: 20),
        _EmailLoginTile(onPressed: _loading ? null : _returnToLogin),
        const SizedBox(height: 26),
        const _OrDivider(),
        const SizedBox(height: 18),
        _buildPortalButtons(),
      ],
    );
  }

  /// Side by side when there is room, stacked on narrow screens or large text.
  Widget _buildPortalButtons() {
    final jobPortal = _OutlinePillButton(
      icon: LucideIcons.briefcase,
      label: 'Job Portal',
      onPressed: _loading ? null : _openJobPortal,
    );
    final adminLogin = _OutlinePillButton(
      icon: LucideIcons.shieldCheck,
      label: 'Admin Login',
      onPressed: _loading ? null : _openAdminLogin,
    );
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 280 * textScale) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [jobPortal, const SizedBox(height: 10), adminLogin],
          );
        }
        return Row(
          children: [
            Expanded(child: jobPortal),
            const SizedBox(width: 12),
            Expanded(child: adminLogin),
          ],
        );
      },
    );
  }

  // ─── Styles ───────────────────────────────────────────────────────────────

  static const TextStyle _fieldTextStyle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.textDark,
  );

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(32),
        borderSide: BorderSide(color: color, width: width),
      );

  static final InputDecoration _phoneDecoration = InputDecoration(
    hintText: 'Enter the Number',
    hintStyle: TextStyle(
      color: AppColors.textMuted.withValues(alpha: 0.6),
      fontSize: 16,
      fontWeight: FontWeight.w500,
    ),
    prefixIcon: const Padding(
      padding: EdgeInsets.only(left: 18, right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.phone, size: 19, color: _deepIndigo),
          SizedBox(width: 8),
          Text(
            '+91',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    ),
    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 52),
    counterText: '',
    filled: true,
    fillColor: _lavender.withValues(alpha: 0.14),
    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
    errorMaxLines: 1,
    errorStyle: const TextStyle(
      color: Colors.transparent,
      fontSize: 0,
      height: 0,
    ),
    border: _border(_inputBorder),
    enabledBorder: _border(_inputBorder),
    disabledBorder: _border(_inputBorder),
    focusedBorder: _border(_deepIndigo, 1.6),
    errorBorder: _border(AppColors.error),
    focusedErrorBorder: _border(AppColors.error, 1.6),
  );
}

// ─── Input formatting ─────────────────────────────────────────────────────────

/// Keeps digits only and drops a pasted or autofilled +91 / 91 / 0 prefix,
/// so the length limit never cuts off the end of the real number.
class _IndianMobileFormatter extends TextInputFormatter {
  static final RegExp _nonDigits = RegExp(r'\D');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    var digits = raw.replaceAll(_nonDigits, '');

    var prefixLength = 0;
    if (raw.trimLeft().startsWith('+91') ||
        (digits.length == 12 && digits.startsWith('91'))) {
      prefixLength = 2;
    } else if (digits.length == 11 && digits.startsWith('0')) {
      prefixLength = 1;
    }
    digits = digits.substring(prefixLength);

    if (digits == raw) return newValue;

    final cursor = newValue.selection.end;
    final digitsBeforeCursor = cursor < 0
        ? digits.length
        : raw.substring(0, cursor).replaceAll(_nonDigits, '').length -
            prefixLength;

    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(
        offset: digitsBeforeCursor.clamp(0, digits.length).toInt(),
      ),
    );
  }
}

// ─── Presentational widgets ───────────────────────────────────────────────────

/// Gradient header with illustration, title, subtitle and an arched bottom.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.title,
    required this.subtitle,
    required this.compact,
  });

  final String title;
  final String subtitle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final titleStyle = compact ? textTheme.titleLarge : textTheme.headlineSmall;

    // Screen height (unlike layout height) does not change when the keyboard
    // opens, so the header stays still while typing.
    final screenHeight = MediaQuery.sizeOf(context).height;
    final showIllustration = screenHeight >= _shortScreenHeight;
    final illustrationHeight = (screenHeight * 0.14)
        .clamp(_minIllustrationHeight, _maxIllustrationHeight)
        .toDouble();

    return ClipPath(
      clipper: const _ArchClipper(depth: _curveDepth),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: _heroGradient),
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            const Positioned.fill(child: _HeroRings()),
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _OuterArchPainter(depth: _curveDepth),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  compact ? 16 : 24,
                  14,
                  compact ? 16 : 24,
                  _curveDepth + 20,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (showIllustration) ...[
                        ExcludeSemantics(
                          child: SvgPicture.asset(
                            _illustrationAsset,
                            height: illustrationHeight,
                            fit: BoxFit.contain,
                            placeholderBuilder: (_) =>
                                SizedBox(height: illustrationHeight),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: titleStyle?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.86),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Concentric translucent rings behind the illustration.
class _HeroRings extends StatelessWidget {
  const _HeroRings();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(painter: const _RingsPainter()),
    );
  }
}

class _RingsPainter extends CustomPainter {
  const _RingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.28);
    final fill = Paint()..color = Colors.white.withValues(alpha: 0.05);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.10);

    // Rings were designed for a 390 dp wide screen.
    final scale = (size.width / 390).clamp(0.8, 1.2).toDouble();

    for (final r in const [72.0, 110.0, 150.0]) {
      canvas.drawCircle(center, r * scale, fill);
      canvas.drawCircle(center, r * scale, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Paints the translucent lavender outer arch peeking just above the white arch.
class _OuterArchPainter extends CustomPainter {
  const _OuterArchPainter({required this.depth});

  final double depth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _lavender.withValues(alpha: 0.4);
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height - 6)
      ..quadraticBezierTo(
        size.width / 2,
        size.height - 6 - (depth + 2) * 2,
        size.width,
        size.height - 6,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _OuterArchPainter oldDelegate) =>
      oldDelegate.depth != depth;
}

/// Clips the bottom edge so the white body arches up in the middle.
class _ArchClipper extends CustomClipper<Path> {
  const _ArchClipper({required this.depth});

  final double depth;

  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height)
      ..quadraticBezierTo(
        size.width / 2,
        size.height - depth * 2,
        size.width,
        size.height,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant _ArchClipper oldClipper) =>
      oldClipper.depth != depth;
}

class _EmailLoginTile extends StatelessWidget {
  const _EmailLoginTile({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(32);

    return Opacity(
      opacity: onPressed == null ? 0.6 : 1,
      child: Material(
        color: _lavender.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: _lavender.withValues(alpha: 0.22)),
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 42,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _lavender.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Icon(
                          LucideIcons.mail,
                          size: 17,
                          color: _deepIndigo,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Flexible(
                        child: Text(
                          'Login with email',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _deepIndigo,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Positioned(
                  right: 16,
                  child: Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: _deepIndigo,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(color: AppColors.borderLight, height: 1)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'OR',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
        ),
        Expanded(child: Divider(color: AppColors.borderLight, height: 1)),
      ],
    );
  }
}

class _OutlinePillButton extends StatelessWidget {
  const _OutlinePillButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        foregroundColor: AppColors.textDark,
        side: BorderSide(color: _lavender.withValues(alpha: 0.35)),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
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
    final radius = BorderRadius.circular(32);

    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        constraints: BoxConstraints(minHeight: AppSizes.buttonHeightLg),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _violet.withValues(alpha: alpha),
              _blueViolet.withValues(alpha: alpha),
              _deepIndigo.withValues(alpha: alpha),
            ],
          ),
          borderRadius: radius,
          boxShadow: loading
              ? const []
              : [
                  BoxShadow(
                    color: _deepIndigo.withValues(alpha: 0.28),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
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
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Center(
                heightFactor: 1,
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
                            Flexible(
                              child: Text(
                                label,
                                textAlign: TextAlign.center,
                                style: _labelStyle,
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
      ),
    );
  }
}
