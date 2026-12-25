import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants/constants.dart';
import '../../routes.dart';
import '../../services/auth_service.dart';
import '../../services/network_connectivity_service.dart';
import '../../widgets/no_internet_gate.dart';
import '../jobs/job_banner_popup.dart';
import '../jobs/public_jobs_screen.dart';
import 'auth_field_border_error.dart';

// ─── Palette ─────────────────────────────────────────────────────────────────
const Color _topIndigo = Color(0xFF6366F1);
const Color _referenceDeepIndigo = Color(0xFF3C2FE3);
const Color _referenceIndigo = Color(0xFF4638E5);
const Color _referenceBlueViolet = Color(0xFF5144E7);
const Color _referenceViolet = Color(0xFF675BE9);
const Color _referenceLavenderViolet = Color(0xFF9B91F0);

const LinearGradient _heroGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [_topIndigo, _referenceIndigo, _referenceDeepIndigo],
);

/// Light status bar icons over the hero, dark navigation icons over the body.
final SystemUiOverlayStyle _overlayStyle = SystemUiOverlayStyle.light.copyWith(
  statusBarColor: Colors.transparent,
  systemNavigationBarColor: Colors.white,
  systemNavigationBarIconBrightness: Brightness.dark,
);

/// Layout constants.
const String _illustrationAsset = 'assets/images/login_illustration.svg';
const double _maxContentWidth = 480;
const double _compactBreakpoint = 360;
const double _curveDepth = 18;
const double _shortScreenHeight = 700;
const double _veryShortScreenHeight = 500;
const double _footerStackWidth = 270;

/// Sign-in screen supporting email or Employee ID login.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.useEmployeeId = false});

  /// Opens with the Employee ID tab first and selected.
  final bool useEmployeeId;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final RegExp _employeeIdPattern =
      RegExp(r'^SHR-?(?:\d{4}|\d{6})$', caseSensitive: false);
  static final RegExp _emailPattern =
      RegExp(r'^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$');

  static final List<TextInputFormatter> _employeeIdFormatters = [
    FilteringTextInputFormatter.deny(RegExp(r'\s')),
    LengthLimitingTextInputFormatter(10), // SHR-123456
  ];
  static final List<TextInputFormatter> _emailFormatters = [
    LengthLimitingTextInputFormatter(254),
  ];

  static const Duration _jobPopupDelay = Duration(seconds: 5);
  static const Duration _jobPopupRetryDelay = Duration(seconds: 1);

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _employeeIdCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  late bool _useEmployeeId;
  bool _obscurePassword = true;
  bool _loading = false;
  int _resetVersion = 0;
  String? _error;
  Timer? _jobPopupTimer;
  bool _jobPopupShown = false;
  bool _connectivityCheckComplete = false;

  // ─── Lifecycle ────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _useEmployeeId = widget.useEmployeeId;
    _scheduleJobPopup();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_checkConnectivityOnEntry());
    });
  }

  @override
  void dispose() {
    _jobPopupTimer?.cancel();
    _emailCtrl.dispose();
    _employeeIdCtrl.dispose();
    _passwordCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  // ─── Job popup ────────────────────────────────────────────────────────────

  Future<void> _checkConnectivityOnEntry() async {
    if (!mounted) return;
    try {
      final network = context.read<NetworkConnectivityService>();
      // Do not let a reused startup result decide whether Login shows the
      // popup. Follow it with a fresh probe, then confirm an offline result
      // once more to filter transient DNS/network initialization failures.
      await network.checkNow(requireFresh: true);
      if (network.isOffline) {
        await network.checkNow(requireFresh: true);
      }
    } catch (_) {
      return;
    }
    if (mounted) setState(() => _connectivityCheckComplete = true);
  }

  /// Shows the job banner once, only while this screen is on top and idle.
  void _scheduleJobPopup([Duration delay = _jobPopupDelay]) {
    _jobPopupTimer?.cancel();
    _jobPopupTimer = Timer(delay, () {
      if (!mounted ||
          _jobPopupShown ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (_loading) {
        _scheduleJobPopup(_jobPopupRetryDelay);
        return;
      }
      final network = context.read<NetworkConnectivityService>();
      if (!_connectivityCheckComplete ||
          network.isChecking ||
          !network.isOnline) {
        _scheduleJobPopup(_jobPopupRetryDelay);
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

  void _changeMethod({required bool employee}) {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    _formKey.currentState?.reset();
    _passwordCtrl.clear();
    setState(() {
      _useEmployeeId = employee;
      _obscurePassword = true;
      _resetVersion++;
      _error = null;
    });
  }

  void _toggleObscure() => setState(() => _obscurePassword = !_obscurePassword);

  /// A server error is stale once the user edits their credentials.
  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _login() async {
    if (_loading || !(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });

    var signedIn = false;
    try {
      final auth = context.read<AuthService>();
      final password = _passwordCtrl.text;
      final error = _useEmployeeId
          ? await auth.loginWithEmployeeId(
              _employeeIdCtrl.text.trim(), password)
          : await auth.loginWithEmailPassword(_emailCtrl.text.trim(), password);
      if (!mounted) return;

      if (error == null) {
        TextInput.finishAutofillContext();
        Navigator.of(context)
            .pushNamedAndRemoveUntil(AppRoutes.dashboard, (_) => false);
        signedIn = true;
      } else {
        setState(() => _error = error);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Login failed. Please try again.');
    } finally {
      // Stay busy after success so a tap during the transition can't resubmit.
      if (mounted && !signedIn) setState(() => _loading = false);
    }
  }

  /// Back on the root route asks before closing the app.
  Future<void> _onPopInvoked(bool didPop, Object? _) async {
    if (didPop) return;
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Exit App?'),
        content: const Text('Do you want to exit Sherize?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    if (shouldExit == true) await SystemNavigator.pop();
  }

  // ─── Validation ───────────────────────────────────────────────────────────

  String? _validateIdentifier(String? value) {
    final input = value?.trim() ?? '';
    if (_useEmployeeId) {
      if (input.isEmpty) return 'Enter your Employee ID';
      return _employeeIdPattern.hasMatch(input)
          ? null
          : 'Enter a valid Employee ID (e.g. SHR-4450)';
    }
    if (input.isEmpty) return 'Enter your email address';
    return _emailPattern.hasMatch(input) ? null : 'Enter a valid email address';
  }

  static String? _validatePassword(String? value) =>
      value == null || value.isEmpty ? 'Enter your password' : null;

  // Header follows the entry mode, not the selected tab.
  String get _title => widget.useEmployeeId ? 'Employee Login' : 'Welcome back';

  String get _subtitle => widget.useEmployeeId
      ? 'Access your Sherize workspace'
      : 'Sign in to continue';

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final connectivityCheckRunning =
        context.select<NetworkConnectivityService, bool>((s) => s.isChecking);

    // Based on screen size (not viewport), so the keyboard doesn't resize it.
    final screenHeight = MediaQuery.sizeOf(context).height;
    final illustrationHeight = screenHeight < _veryShortScreenHeight
        ? 0.0
        : screenHeight < _shortScreenHeight
            ? 72.0
            : 96.0;

    return NoInternetGate(
      showCheckingOverlay: false,
      showOfflineOverlay:
          _connectivityCheckComplete && !connectivityCheckRunning,
      child: PopScope(
        canPop: Navigator.of(context).canPop(),
        onPopInvokedWithResult: _onPopInvoked,
        child: Scaffold(
          resizeToAvoidBottomInset: true,
          backgroundColor: AppColors.surface,
          body: AnnotatedRegion<SystemUiOverlayStyle>(
            value: _overlayStyle,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _buildBody(illustrationHeight),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _StatusBarFill(controller: _scrollCtrl),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(double illustrationHeight) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < _compactBreakpoint;
        final hPad = compact ? AppSizes.base : AppSizes.screenPaddingH;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: SingleChildScrollView(
              controller: _scrollCtrl,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: ColoredBox(
                  color: Colors.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RepaintBoundary(
                        child: _Hero(
                          title: _title,
                          subtitle: _subtitle,
                          illustrationHeight: illustrationHeight,
                        ),
                      ),
                      // Keeps content clear of gesture bars and side cutouts.
                      SafeArea(
                        top: false,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            hPad,
                            AppSizes.base,
                            hPad,
                            AppSizes.base,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _MethodTabs(
                                employeeFirst: widget.useEmployeeId,
                                selectedEmployee: _useEmployeeId,
                                onChanged: _loading
                                    ? null
                                    : (value) => _changeMethod(employee: value),
                              ),
                              const SizedBox(height: 16),
                              _buildForm(),
                              const SizedBox(height: 16),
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
    );
  }

  Widget _buildForm() {
    final employee = _useEmployeeId;

    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FieldLabel(employee ? 'Employee ID' : 'Email address'),
            // Distinct keys reset field state when switching method.
            AuthFieldBorderError(
              key: ValueKey(employee ? 'login-employee' : 'login-email'),
              resetVersion: _resetVersion,
              validator: _validateIdentifier,
              builder: (context, fieldKey, validator, clearFieldError) =>
                  TextFormField(
                key: fieldKey,
                controller: employee ? _employeeIdCtrl : _emailCtrl,
                enabled: !_loading,
                keyboardType:
                    employee ? TextInputType.text : TextInputType.emailAddress,
                textCapitalization: employee
                    ? TextCapitalization.characters
                    : TextCapitalization.none,
                textInputAction: TextInputAction.next,
                autofillHints: employee
                    ? const [AutofillHints.username]
                    : const [AutofillHints.username, AutofillHints.email],
                inputFormatters:
                    employee ? _employeeIdFormatters : _emailFormatters,
                autocorrect: false,
                enableSuggestions: false,
                // Leaves room to see the password field above the keyboard.
                scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
                style: _FieldStyle.text,
                decoration:
                    employee ? _FieldStyle.employeeId : _FieldStyle.email,
                validator: validator,
                onChanged: (value) {
                  clearFieldError();
                  _clearError(value);
                },
              ),
            ),
            const SizedBox(height: 16),
            const _FieldLabel('Password'),
            AuthFieldBorderError(
              key: const ValueKey('login-password'),
              resetVersion: _resetVersion,
              validator: _validatePassword,
              builder: (context, fieldKey, validator, clearFieldError) =>
                  TextFormField(
                key: fieldKey,
                controller: _passwordCtrl,
                enabled: !_loading,
                obscureText: _obscurePassword,
                keyboardType: TextInputType.visiblePassword,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                // Leaves room to see the Sign in button above the keyboard.
                scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
                style: _FieldStyle.text,
                decoration: _FieldStyle.password.copyWith(
                  suffixIcon: IconButton(
                    tooltip:
                        _obscurePassword ? 'Show password' : 'Hide password',
                    onPressed: _loading ? null : _toggleObscure,
                    icon: Icon(
                      _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                      size: 20,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                validator: validator,
                onChanged: (value) {
                  clearFieldError();
                  _clearError(value);
                },
                onFieldSubmitted: (_) => _login(),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: _ErrorMessage(message: _error!),
                    ),
            ),
            const SizedBox(height: 18),
            _SignInButton(
              loading: _loading,
              onPressed: _loading ? null : _login,
            ),
          ],
        ),
      ),
    );
  }

  /// Links are disabled while a sign-in is in progress.
  VoidCallback? _whenIdle(VoidCallback action) => _loading ? null : action;

  Widget _buildFooter() {
    final navigator = Navigator.of(context);

    final jobPortal = _OutlinePillButton(
      icon: LucideIcons.briefcase,
      label: 'Job Portal',
      onPressed: _whenIdle(() => navigator.pushNamed(AppRoutes.publicJobs)),
    );
    final adminLogin = _OutlinePillButton(
      icon: LucideIcons.shieldCheck,
      label: 'Admin Login',
      onPressed: _whenIdle(() => navigator.pushNamed(AppRoutes.adminLogin)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RegisterTile(
          onPressed: _whenIdle(() => navigator.pushNamed(AppRoutes.signup)),
        ),
        const SizedBox(height: 14),
        const _OrDivider(),
        const SizedBox(height: 12),
        // Stacks the buttons when narrow or large text would truncate them.
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;

            if (constraints.maxWidth < _footerStackWidth * textScale) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  jobPortal,
                  const SizedBox(height: 10),
                  adminLogin,
                ],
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
        ),
      ],
    );
  }
}

// ─── Field styling (built once, reused every build) ──────────────────────────

abstract final class _FieldStyle {
  static const TextStyle text = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.textDark,
  );

  static final InputDecoration email =
      _decoration('Enter the Email', LucideIcons.mail);
  static final InputDecoration employeeId =
      _decoration('Enter the ID', LucideIcons.contact2);
  static final InputDecoration password =
      _decoration('Enter your password', LucideIcons.lock);

  static final Color _fill = _referenceLavenderViolet.withValues(alpha: 0.14);
  static final OutlineInputBorder _none = _border(Colors.transparent);

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(32),
        borderSide: BorderSide(color: color, width: width),
      );

  static InputDecoration _decoration(String hint, IconData icon) =>
      InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          color: AppColors.textMuted.withValues(alpha: 0.6),
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 18, right: 12),
          child: Icon(icon, size: 19, color: _referenceDeepIndigo),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 52),
        filled: true,
        fillColor: _fill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
        errorMaxLines: 1,
        errorStyle: const TextStyle(
          color: Colors.transparent,
          fontSize: 0,
          height: 0,
        ),
        border: _none,
        enabledBorder: _none,
        disabledBorder: _none,
        focusedBorder: _border(_referenceDeepIndigo, 1.6),
        errorBorder: _border(AppColors.error),
        focusedErrorBorder: _border(AppColors.error, 1.6),
      );
}

// ─── Presentational widgets ──────────────────────────────────────────────────

/// Fades in behind the status bar once the hero scrolls, so the light status
/// icons never sit on the white body.
class _StatusBarFill extends StatelessWidget {
  const _StatusBarFill({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.paddingOf(context).top;

    return IgnorePointer(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final offset = controller.hasClients ? controller.offset : 0.0;
          return ColoredBox(
            color: _topIndigo.withValues(
              alpha: (offset / 16).clamp(0.0, 1.0),
            ),
            child: SizedBox(height: height),
          );
        },
      ),
    );
  }
}

/// Gradient header with illustration, title, subtitle and an arched bottom.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.title,
    required this.subtitle,
    required this.illustrationHeight,
  });

  final String title;
  final String subtitle;

  /// Zero hides the illustration.
  final double illustrationHeight;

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
                padding: const EdgeInsets.fromLTRB(
                  24,
                  12,
                  24,
                  _curveDepth + 16,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (illustrationHeight > 0) ...[
                        ExcludeSemantics(
                          child: SvgPicture.asset(
                            _illustrationAsset,
                            height: illustrationHeight,
                            fit: BoxFit.contain,
                            placeholderBuilder: (_) =>
                                SizedBox(height: illustrationHeight),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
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
    return const IgnorePointer(child: CustomPaint(painter: _RingsPainter()));
  }
}

class _RingsPainter extends CustomPainter {
  const _RingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.30);
    final fill = Paint()..color = Colors.white.withValues(alpha: 0.05);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.10);

    for (final r in const [64.0, 100.0, 140.0]) {
      canvas.drawCircle(center, r, fill);
      canvas.drawCircle(center, r, stroke);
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
    final paint = Paint()
      ..color = _referenceLavenderViolet.withValues(alpha: 0.4);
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

/// Small bold label shown above a field.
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

/// Pill tabs. `true` = Employee ID, `false` = Email.
class _MethodTabs extends StatelessWidget {
  const _MethodTabs({
    required this.employeeFirst,
    required this.selectedEmployee,
    required this.onChanged,
  });

  final bool employeeFirst;
  final bool selectedEmployee;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final options = employeeFirst ? const [true, false] : const [false, true];

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: onChanged == null ? 0.6 : 1,
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(
              child: _MethodTab(
                employee: options[i],
                selected: options[i] == selectedEmployee,
                onChanged: onChanged,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MethodTab extends StatelessWidget {
  const _MethodTab({
    required this.employee,
    required this.selected,
    required this.onChanged,
  });

  final bool employee;
  final bool selected;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final color = selected ? _referenceDeepIndigo : AppColors.textDark;
    final onChanged = this.onChanged;
    const radius = BorderRadius.all(Radius.circular(32));

    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        height: 48,
        decoration: BoxDecoration(
          color: selected
              ? _referenceLavenderViolet.withValues(alpha: 0.16)
              : _referenceLavenderViolet.withValues(alpha: 0.08),
          borderRadius: radius,
          border: Border.all(
            color: selected
                ? _referenceLavenderViolet.withValues(alpha: 0.6)
                : Colors.transparent,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onChanged == null || selected
                ? null
                : () => onChanged(employee),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      employee ? LucideIcons.contact2 : LucideIcons.mail,
                      size: 16,
                      color: color,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      employee ? 'Employee ID' : 'Email',
                      style: TextStyle(
                        color: color,
                        fontSize: 14.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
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
  }
}

/// "New to Sherize?" card that opens mobile registration.
class _RegisterTile extends StatelessWidget {
  const _RegisterTile({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(32);

    return Opacity(
      opacity: onPressed == null ? 0.6 : 1,
      child: Material(
        color: _referenceLavenderViolet.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: _referenceLavenderViolet.withValues(alpha: 0.22),
          ),
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _referenceLavenderViolet.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Icon(
                    LucideIcons.smartphone,
                    size: 17,
                    color: _referenceDeepIndigo,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'New to Sherize?',
                        style: TextStyle(
                          color: AppColors.textDark,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Register with mobile number',
                        style: TextStyle(
                          color: _referenceDeepIndigo,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: _referenceDeepIndigo,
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
        side: BorderSide(
          color: _referenceLavenderViolet.withValues(alpha: 0.35),
        ),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Inline error with a slim left accent bar; announced by screen readers.
class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage({required this.message});

  final String message;

  static final BoxDecoration _decoration = BoxDecoration(
    color: AppColors.error.withValues(alpha: 0.06),
    border: const Border(left: BorderSide(color: AppColors.error, width: 3)),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: _decoration,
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
      ),
    );
  }
}

/// Gradient primary button that dims and shows a spinner while loading.
class _SignInButton extends StatelessWidget {
  const _SignInButton({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback? onPressed;

  static final BorderRadius _radius = BorderRadius.circular(32);

  // Both states are precomputed instead of rebuilt each frame.
  static final BoxDecoration _idleDecoration = _decoration(loading: false);
  static final BoxDecoration _loadingDecoration = _decoration(loading: true);

  static BoxDecoration _decoration({required bool loading}) {
    final alpha = loading ? 0.6 : 1.0;
    return BoxDecoration(
      gradient: LinearGradient(
        colors: [
          _referenceViolet.withValues(alpha: alpha),
          _referenceBlueViolet.withValues(alpha: alpha),
          _referenceDeepIndigo.withValues(alpha: alpha),
        ],
      ),
      borderRadius: _radius,
      boxShadow: loading
          ? const []
          : [
              BoxShadow(
                color: _referenceDeepIndigo.withValues(alpha: 0.28),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
    );
  }

  static final Color _splash = Colors.white.withValues(alpha: 0.12);
  static final Color _highlight = Colors.white.withValues(alpha: 0.06);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        // A minimum, so large accessibility text is never clipped.
        constraints: BoxConstraints(minHeight: AppSizes.buttonHeightLg),
        decoration: loading ? _loadingDecoration : _idleDecoration,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPressed,
            borderRadius: _radius,
            splashColor: _splash,
            highlightColor: _highlight,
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
                    : const Row(
                        key: ValueKey('label'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Sign in',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(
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
