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

// ─── Palette & constants ─────────────────────────────────────────────────────
const Color _topIndigo = Color(0xFF6366F1);
const Color _deepIndigo = Color(0xFF3C2FE3);
const Color _indigo = Color(0xFF4638E5);
const Color _blueViolet = Color(0xFF5144E7);
const Color _violet = Color(0xFF675BE9);
const Color _inputBorder = Color(0xFFE3E0F5);
const Color _lavenderFill = Color(0x249B91F0);
const Color _lavenderArch40 = Color(0x669B91F0);
const Color _white05 = Color(0x0DFFFFFF);
const Color _white10 = Color(0x1AFFFFFF);
const Color _white86 = Color(0xDBFFFFFF);
const Color _white12 = Color(0x1FFFFFFF);
const Color _white06Highlight = Color(0x0FFFFFFF);

const String _illustrationAsset = 'assets/images/admin_login_illustration.svg';

const double _maxContentWidth = 480;
const double _compactBreakpoint = 360;
const double _shortScreenHeight = 480; // e.g. phones in landscape
const double _curveDepth = 22;
const Duration _popupDelay = Duration(seconds: 5);
const Duration _popupRetryDelay = Duration(seconds: 1);

const SystemUiOverlayStyle _overlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarBrightness: Brightness.dark,
  statusBarIconBrightness: Brightness.light,
  systemNavigationBarColor: Colors.white,
  systemNavigationBarIconBrightness: Brightness.dark,
);

const LinearGradient _heroGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [_topIndigo, _indigo, _deepIndigo],
);

const LinearGradient _buttonGradient = LinearGradient(
  colors: [_violet, _blueViolet, _deepIndigo],
);

const LinearGradient _buttonGradientLoading = LinearGradient(
  colors: [Color(0x99675BE9), Color(0x995144E7), Color(0x993C2FE3)],
);

const List<BoxShadow> _buttonShadow = [
  BoxShadow(color: Color(0x473C2FE3), blurRadius: 18, offset: Offset(0, 8)),
];

const TextStyle _fieldTextStyle = TextStyle(
  fontSize: 15,
  fontWeight: FontWeight.w600,
  color: AppColors.textDark,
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
  static final RegExp _emailPattern =
      RegExp(r'^[^\s@]+@[^\s@.]+(\.[^\s@.]+)+$');

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _scrollController = ScrollController();

  bool _isLoading = false;
  String? _errorMessage;
  Timer? _jobPopupTimer;
  bool _jobPopupShown = false;

  @override
  void initState() {
    super.initState();
    _scheduleJobPopup();
  }

  @override
  void dispose() {
    _jobPopupTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ─── Job popup ────────────────────────────────────────────────────────────

  void _scheduleJobPopup([Duration delay = _popupDelay]) {
    _jobPopupTimer?.cancel();
    _jobPopupTimer = Timer(delay, () {
      if (!mounted ||
          _jobPopupShown ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      // Don't interrupt an in-flight login; retry shortly.
      if (_isLoading) {
        _scheduleJobPopup(_popupRetryDelay);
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

  // ─── Actions ──────────────────────────────────────────────────────────────

  Future<void> _handleLogin() async {
    if (_isLoading) return; // prevent double submit

    _clearError();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isLoading = true);

    String? error;
    try {
      error = await context.read<AuthService>().adminLogin(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
    } catch (e, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: e, stack: stack, library: 'admin login'),
      );
      error = 'Something went wrong. Please try again.';
    }

    if (!mounted) return;

    if (error == null) {
      TextInput.finishAutofillContext(); // offer to save credentials
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.adminRoleSelect,
        (route) => false,
      );
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = error;
      });
    }
  }

  void _clearError() {
    if (_errorMessage != null) setState(() => _errorMessage = null);
  }

  void _backToLogin() =>
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);

  static String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Enter your email address';
    return _emailPattern.hasMatch(email) ? null : 'Enter a valid email address';
  }

  static String? _validatePassword(String? value) =>
      value == null || value.isEmpty ? 'Enter your password' : null;

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final short = screen.height < _shortScreenHeight;
    // Based on screen height, so it doesn't jump when the keyboard opens.
    final artHeight =
        short ? 0.0 : (screen.height * 0.18).clamp(88.0, 144.0).toDouble();

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppColors.surface,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _overlayStyle,
        child: Stack(
          fit: StackFit.expand,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final hPad = constraints.maxWidth < _compactBreakpoint
                    ? AppSizes.base
                    : AppSizes.screenPaddingH;

                return Center(
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(maxWidth: _maxContentWidth),
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const ClampingScrollPhysics(),
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: constraints.maxHeight),
                        child: ColoredBox(
                          color: Colors.white,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _Hero(
                                title: 'Admin Login',
                                subtitle: 'Sign in to access the admin panel',
                                artHeight: artHeight,
                                topPadding: short ? 12 : 24,
                              ),
                              // Keeps content clear of notches and nav bars.
                              SafeArea(
                                top: false,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: hPad,
                                    vertical: AppSizes.lg,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _buildForm(),
                                      const SizedBox(height: 18),
                                      _buildBackButton(),
                                      const SizedBox(height: 10),
                                      const _AuthorizedNotice(),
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
            // Keeps the white status bar icons readable over white content.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: topInset,
              child: IgnorePointer(
                child: ListenableBuilder(
                  listenable: _scrollController,
                  builder: (context, child) {
                    final visible = screen.width > _maxContentWidth ||
                        (_scrollController.hasClients &&
                            _scrollController.offset > 0);
                    return Opacity(opacity: visible ? 1 : 0, child: child);
                  },
                  child: const ColoredBox(color: _topIndigo),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackButton() {
    return Center(
      child: TextButton.icon(
        onPressed: _isLoading ? null : _backToLogin,
        icon: const Icon(LucideIcons.arrowLeft, size: 16),
        label: const Text('Back to Login'),
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: _deepIndigo,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: AutofillGroup(
        // Only save credentials after a successful login.
        onDisposeAction: AutofillContextAction.cancel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _FieldLabel('Email address'),
            AuthFieldBorderError(
              validator: _validateEmail,
              builder: (context, fieldKey, validator, clearFieldError) =>
                  TextFormField(
                key: fieldKey,
                controller: _emailController,
                readOnly: _isLoading,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                enableSuggestions: false,
                scrollPadding: const EdgeInsets.only(bottom: 120),
                onChanged: (_) {
                  clearFieldError();
                  _clearError();
                },
                style: _fieldTextStyle,
                decoration: _fieldDecoration(
                  hint: 'Enter the Email',
                  icon: LucideIcons.mail,
                ),
                validator: validator,
              ),
            ),
            const SizedBox(height: 16),
            const _FieldLabel('Password'),
            _PasswordField(
              controller: _passwordController,
              readOnly: _isLoading,
              validator: _validatePassword,
              onChanged: (_) => _clearError(),
              onSubmitted: _handleLogin,
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              child: _errorMessage == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: _ErrorMessage(message: _errorMessage!),
                    ),
            ),
            const SizedBox(height: 24),
            _PrimaryButton(
              label: 'Login as Admin',
              loading: _isLoading,
              onPressed: _isLoading ? null : _handleLogin,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Field styling ───────────────────────────────────────────────────────────

OutlineInputBorder _border(Color color, [double width = 1]) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(32),
      borderSide: BorderSide(color: color, width: width),
    );

InputDecoration _fieldDecoration({
  required String hint,
  required IconData icon,
  Widget? suffixIcon,
}) =>
    InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: AppColors.textPlaceholder,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 18, right: 12),
        child: Icon(icon, size: 19, color: _deepIndigo),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 52),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: _lavenderFill,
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

// ─── Presentational widgets ──────────────────────────────────────────────────

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.textDark,
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Owns its visibility state, so the eye toggle rebuilds only this field.
class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.controller,
    required this.readOnly,
    required this.onChanged,
    required this.onSubmitted,
    this.validator,
  });

  final TextEditingController controller;
  final bool readOnly;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;
  final FormFieldValidator<String>? validator;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return AuthFieldBorderError(
      validator: widget.validator,
      builder: (context, fieldKey, validator, clearFieldError) => TextFormField(
        key: fieldKey,
        controller: widget.controller,
        readOnly: widget.readOnly,
        obscureText: _obscure,
        keyboardType: TextInputType.visiblePassword,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.password],
        autocorrect: false,
        enableSuggestions: false,
        scrollPadding: const EdgeInsets.only(bottom: 120),
        validator: validator,
        onChanged: (value) {
          clearFieldError();
          widget.onChanged(value);
        },
        onFieldSubmitted: (_) => widget.onSubmitted(),
        style: _fieldTextStyle,
        decoration: _fieldDecoration(
          hint: '••••••••',
          icon: LucideIcons.lock,
          suffixIcon: IconButton(
            tooltip: _obscure ? 'Show password' : 'Hide password',
            onPressed: () => setState(() => _obscure = !_obscure),
            icon: Icon(
              _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
              size: 20,
              color: AppColors.textDark,
            ),
          ),
        ),
      ),
    );
  }
}

/// Gradient header with illustration, title, subtitle and an arched bottom.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.title,
    required this.subtitle,
    required this.artHeight,
    required this.topPadding,
  });

  final String title;
  final String subtitle;
  final double artHeight; // 0 hides the illustration
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ClipPath(
      clipper: const _ArchClipper(depth: _curveDepth),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: _heroGradient),
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _RingsPainter()),
              ),
            ),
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
                  24,
                  topPadding,
                  24,
                  _curveDepth + 28,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (artHeight > 0) ...[
                        ExcludeSemantics(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: SvgPicture.asset(
                              _illustrationAsset,
                              height: artHeight,
                              fit: BoxFit.contain,
                              placeholderBuilder: (_) =>
                                  SizedBox(height: artHeight),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          style: textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: _white86,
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
class _RingsPainter extends CustomPainter {
  const _RingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.30);
    final fill = Paint()..color = _white05;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _white10;

    for (final r in const [80.0, 125.0, 175.0]) {
      canvas.drawCircle(center, r, fill);
      canvas.drawCircle(center, r, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _RingsPainter oldDelegate) => false;
}

/// Translucent lavender arch peeking just above the white arch.
class _OuterArchPainter extends CustomPainter {
  const _OuterArchPainter({required this.depth});

  final double depth;

  @override
  void paint(Canvas canvas, Size size) {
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
    canvas.drawPath(path, Paint()..color = _lavenderArch40);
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
    return Path()
      ..lineTo(0, size.height)
      ..quadraticBezierTo(
        size.width / 2,
        size.height - depth * 2,
        size.width,
        size.height,
      )
      ..lineTo(size.width, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant _ArchClipper oldClipper) =>
      oldClipper.depth != depth;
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
        Flexible(
          child: Text(
            'Authorized personnel only',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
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

  static const _loadingIndicator = SizedBox(
    key: ValueKey('loading'),
    width: 22,
    height: 22,
    child: CircularProgressIndicator(
      strokeWidth: 2,
      color: Colors.white,
      semanticsLabel: 'Signing in',
    ),
  );

  static const _labelStyle = TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.2,
  );

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(32);

    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: AppSizes.buttonHeightLg,
        decoration: BoxDecoration(
          gradient: loading ? _buttonGradientLoading : _buttonGradient,
          borderRadius: radius,
          boxShadow: loading ? const [] : _buttonShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPressed,
            borderRadius: radius,
            splashColor: _white12,
            highlightColor: _white06Highlight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: loading
                      ? _loadingIndicator
                      // Shrinks instead of overflowing with large fonts.
                      : FittedBox(
                          key: const ValueKey('label'),
                          fit: BoxFit.scaleDown,
                          child: Row(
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
        ),
      ),
    );
  }
}
