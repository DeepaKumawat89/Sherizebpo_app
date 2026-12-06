

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants/constants.dart';
import '../../routes.dart';
import '../../services/auth_service.dart';
import '../../services/network_connectivity_service.dart';
import '../../widgets/no_internet_gate.dart';
import '../jobs/job_banner_popup.dart';
import '../jobs/public_jobs_screen.dart';

// ─── Palette ─────────────────────────────────────────────────────────────────
const Color _headerIndigo = Color(0xFF6366F1);
const Color _referenceDeepIndigo = Color(0xFF3C2FE3);
const Color _referenceIndigo = Color(0xFF4638E5);
const Color _referenceBlueViolet = Color(0xFF5144E7);
const Color _referenceViolet = Color(0xFF675BE9);
const Color _referenceLavenderViolet = Color(0xFF9B91F0);

const LinearGradient _indigoGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_headerIndigo, _referenceIndigo, _referenceDeepIndigo],
);

/// Layout breakpoints.
const double _wideBreakpoint = 760;
const double _compactBreakpoint = 360;
const double _formMaxWidth = 420;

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
  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static const Duration _jobPopupDelay = Duration(seconds: 5);
  static const Duration _jobPopupRetryDelay = Duration(seconds: 1);

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _employeeIdCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  late bool _useEmployeeId;
  bool _obscurePassword = true;
  bool _loading = false;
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
    super.dispose();
  }

  // ─── Job popup ────────────────────────────────────────────────────────────

  Future<void> _checkConnectivityOnEntry() async {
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
      _error = null;
    });
  }

  void _toggleObscure() => setState(() => _obscurePassword = !_obscurePassword);

  Future<void> _login() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });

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
      } else {
        setState(() => _error = error);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Login failed. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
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
    if (shouldExit == true) SystemNavigator.pop();
  }

  // ─── Validation ───────────────────────────────────────────────────────────

  String? _validateIdentifier(String? value) {
    final input = value?.trim() ?? '';
    if (_useEmployeeId) {
      return _employeeIdPattern.hasMatch(input)
          ? null
          : 'Enter a valid Employee ID (e.g. SHR-4450)';
    }
    return _emailPattern.hasMatch(input) ? null : 'Enter a valid email address';
  }

  static String? _validatePassword(String? value) =>
      value == null || value.isEmpty ? 'Enter your password' : null;

  // Header follows the entry mode, not the selected tab.
  String get _title => widget.useEmployeeId ? 'Employee Login' : 'Welcome back';

  String get _subtitle => widget.useEmployeeId
      ? 'Access your Sherize workspace'
      : 'Sign in to continue to Sherize';

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final connectivityCheckRunning =
        context.select<NetworkConnectivityService, bool>((s) => s.isChecking);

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
          body: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;

              // Phones: single form column.
              if (width < _wideBreakpoint) {
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle.dark,
                  child: SafeArea(
                    child: _buildFormPane(compact: width < _compactBreakpoint),
                  ),
                );
              }

              // Tablets/desktop: brand panel + form side by side.
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle.light,
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: _BrandPanel(title: _title, subtitle: _subtitle),
                    ),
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
      ),
    );
  }

  /// Heading → tabs → form → links, vertically centered when it fits.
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
            minHeight: math.max(0, constraints.maxHeight - AppSizes.lg * 2),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _formMaxWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: _IconChip(icon: LucideIcons.logIn),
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
                  const SizedBox(height: 6),
                  Text(
                    _subtitle,
                    style: textTheme.bodyLarge
                        ?.copyWith(color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 28),
                  _MethodTabs(
                    employeeFirst: widget.useEmployeeId,
                    selectedEmployee: _useEmployeeId,
                    onChanged: _loading
                        ? null
                        : (value) => _changeMethod(employee: value),
                  ),
                  const SizedBox(height: 28),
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
    final employee = _useEmployeeId;

    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Distinct keys reset field state when switching method.
            TextFormField(
              key: ValueKey(employee ? 'login-employee' : 'login-email'),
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
                  : const [AutofillHints.email],
              autocorrect: false,
              enableSuggestions: false,
              style: _FieldStyle.text,
              decoration: employee ? _FieldStyle.employeeId : _FieldStyle.email,
              validator: _validateIdentifier,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('login-password'),
              controller: _passwordCtrl,
              enabled: !_loading,
              obscureText: _obscurePassword,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              style: _FieldStyle.text,
              decoration: _FieldStyle.password.copyWith(
                suffixIcon: IconButton(
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                  onPressed: _loading ? null : _toggleObscure,
                  icon: Icon(
                    _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              validator: _validatePassword,
              onFieldSubmitted: (_) => _login(),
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
            _SignInButton(
              loading: _loading,
              onPressed: _loading ? null : _login,
            ),
          ],
        ),
      ),
    );
  }

  static final ButtonStyle _registerLinkStyle = TextButton.styleFrom(
    minimumSize: const Size(0, 44),
    foregroundColor: _referenceDeepIndigo,
    textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
  );

  static final ButtonStyle _mutedLinkStyle = TextButton.styleFrom(
    minimumSize: const Size(0, 44),
    foregroundColor: AppColors.textMuted,
    textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
  );

  /// Links are disabled while a sign-in is in progress.
  VoidCallback? _whenIdle(VoidCallback action) => _loading ? null : action;

  Widget _buildFooter() {
    final navigator = Navigator.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'New to Sherize?',
              style: TextStyle(color: AppColors.textMuted, fontSize: 14),
            ),
            TextButton.icon(
              onPressed: _whenIdle(() => navigator.pushNamed(AppRoutes.signup)),
              icon: const Icon(LucideIcons.smartphone, size: 16),
              label: const Text('Register with mobile number'),
              style: _registerLinkStyle,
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
              onPressed: _whenIdle(
                () => navigator.pushNamed(AppRoutes.publicJobs),
              ),
              icon: const Icon(LucideIcons.briefcase, size: 16),
              label: const Text('Job Portal'),
              style: _mutedLinkStyle,
            ),
            TextButton.icon(
              onPressed:
                  _whenIdle(() => navigator.pushNamed(AppRoutes.adminLogin)),
              icon: const Icon(LucideIcons.shieldCheck, size: 16),
              label: const Text('Admin Login'),
              style: _mutedLinkStyle,
            ),
          ],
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
      _decoration('Email address', LucideIcons.mail);
  static final InputDecoration employeeId =
      _decoration('Employee ID', LucideIcons.user);
  static final InputDecoration password =
      _decoration('Password', LucideIcons.lock);

  static final Color _fill = _referenceLavenderViolet.withValues(alpha: 0.08);
  static final OutlineInputBorder _none = _border(Colors.transparent);

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        borderSide: BorderSide(color: color, width: width),
      );

  static InputDecoration _decoration(String label, IconData icon) =>
      InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: AppColors.textLabel,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: const TextStyle(
          color: _referenceDeepIndigo,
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
        fillColor: _fill,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        errorMaxLines: 3,
        border: _none,
        enabledBorder: _none,
        disabledBorder: _none,
        focusedBorder: _border(_referenceDeepIndigo, 1.6),
        errorBorder: _border(AppColors.error),
        focusedErrorBorder: _border(AppColors.error, 1.6),
      );
}

// ─── Presentational widgets ──────────────────────────────────────────────────

/// Small lavender-tinted icon square above the title.
class _IconChip extends StatelessWidget {
  const _IconChip({required this.icon});

  final IconData icon;

  static final BoxDecoration _decoration = BoxDecoration(
    color: _referenceLavenderViolet.withValues(alpha: 0.16),
    borderRadius: BorderRadius.circular(16),
  );

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 56,
        height: 56,
        decoration: _decoration,
        child: Icon(icon, size: 26, color: _referenceDeepIndigo),
      ),
    );
  }
}

/// Full-height indigo panel shown beside the form on wide screens.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  static final BoxDecoration _badgeDecoration = BoxDecoration(
    color: Colors.white.withValues(alpha: 0.14),
    borderRadius: BorderRadius.circular(24),
    border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
  );
  static final Color _subtitleColor = Colors.white.withValues(alpha: 0.84);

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
                  Container(
                    width: 88,
                    height: 88,
                    decoration: _badgeDecoration,
                    child: const Icon(
                      LucideIcons.logIn,
                      size: 40,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: AppSizes.lg),
                  Text(
                    title,
                    style: textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    style: textTheme.bodyLarge?.copyWith(color: _subtitleColor),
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

/// Decorative translucent circle on the brand panel.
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

/// Flat underline tabs. `true` = Employee ID, `false` = Email.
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
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.borderLight)),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Row(
            children: [
              for (final employee in options)
                Expanded(
                  child: _MethodTab(
                    employee: employee,
                    selected: employee == selectedEmployee,
                    onChanged: onChanged,
                  ),
                ),
            ],
          ),
        ),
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
    final color = selected ? _referenceDeepIndigo : AppColors.textMuted;
    final onChanged = this.onChanged;

    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onChanged == null || selected ? null : () => onChanged(employee),
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        employee ? LucideIcons.user : LucideIcons.mail,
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
            // Animated underline for the active tab.
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              height: 3,
              decoration: BoxDecoration(
                color: selected ? _referenceDeepIndigo : Colors.transparent,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(3)),
              ),
            ),
          ],
        ),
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
    );
  }
}

/// Gradient primary button that dims and shows a spinner while loading.
class _SignInButton extends StatelessWidget {
  const _SignInButton({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback? onPressed;

  static final BorderRadius _radius = BorderRadius.circular(AppSizes.radiusLg);

  // Both states are precomputed instead of rebuilt each frame.
  static final BoxDecoration _idleDecoration = _decoration(loading: false);
  static final BoxDecoration _loadingDecoration = _decoration(loading: true);

  static BoxDecoration _decoration({required bool loading}) {
    final alpha = loading ? 0.6 : 1.0;
    return BoxDecoration(
      gradient: LinearGradient(
        colors: [
          _referenceDeepIndigo.withValues(alpha: alpha),
          _referenceBlueViolet.withValues(alpha: alpha),
          _referenceViolet.withValues(alpha: alpha),
        ],
      ),
      borderRadius: _radius,
      boxShadow: loading
          ? const []
          : [
              BoxShadow(
                color: _referenceDeepIndigo.withValues(alpha: 0.25),
                blurRadius: 16,
                offset: const Offset(0, 6),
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
        height: AppSizes.buttonHeightLg,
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
