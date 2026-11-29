import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/constants/constants.dart';
import '../../services/auth_service.dart';
import '../../routes.dart';
import '../jobs/job_banner_popup.dart';
import '../jobs/public_jobs_screen.dart';
import '../../widgets/developer_credit.dart';

// ─── Palette (unchanged) ─────────────────────────────────────────────────────
const Color _headerIndigo = Color(0xFF6366F1);
const Color _referenceDeepIndigo = Color(0xFF3C2FE3);
const Color _referenceIndigo = Color(0xFF4638E5);
const Color _referenceBlueViolet = Color(0xFF5144E7);
const Color _referenceViolet = Color(0xFF675BE9);
const Color _referenceLavenderViolet = Color(0xFF9B91F0);

const String _logoAsset = 'assets/images/sherize_logo.png';

const LinearGradient _indigoGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_headerIndigo, _referenceIndigo, _referenceDeepIndigo],
);

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.useEmployeeId = false});

  final bool useEmployeeId;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final RegExp _employeeIdPattern =
      RegExp(r'^SHR-?(?:\d{4}|\d{6})$', caseSensitive: false);
  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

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

  // ─── Lifecycle & logic (behaviour unchanged) ──────────────────────────────

  @override
  void initState() {
    super.initState();
    _useEmployeeId = widget.useEmployeeId;
    _scheduleJobPopup();
  }

  void _scheduleJobPopup([Duration delay = const Duration(seconds: 5)]) {
    _jobPopupTimer?.cancel();
    _jobPopupTimer = Timer(delay, () {
      if (!mounted ||
          _jobPopupShown ||
          ModalRoute.of(context)?.isCurrent != true) return;
      if (_loading) {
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
    _emailCtrl.dispose();
    _employeeIdCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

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

  Future<void> _login() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthService>();
      final error = _useEmployeeId
          ? await auth.loginWithEmployeeId(
              _employeeIdCtrl.text.trim(), _passwordCtrl.text)
          : await auth.loginWithEmailPassword(
              _emailCtrl.text.trim(), _passwordCtrl.text);
      if (!mounted) return;
      if (error == null) {
        TextInput.finishAutofillContext();
        Navigator.of(context)
            .pushNamedAndRemoveUntil(AppRoutes.dashboard, (_) => false);
      } else {
        setState(() => _error = error);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Login failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool?> _confirmExit() {
    return showDialog<bool>(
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
  }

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

  String get _title => widget.useEmployeeId ? 'Employee Login' : 'Welcome back';

  String get _subtitle => widget.useEmployeeId
      ? 'Access your Sherize workspace'
      : 'Sign in to continue to Sherize';

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: Navigator.of(context).canPop(),
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldExit = await _confirmExit();
        if (shouldExit == true) SystemNavigator.pop();
      },
      child: Scaffold(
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
                  Expanded(
                    flex: 5,
                    child: _BrandPanel(title: _title, subtitle: _subtitle),
                  ),
                  Expanded(
                    flex: 6,
                    child: SafeArea(
                      left: false,
                      child: _buildFormPane(compact: false, showBadge: false),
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

  /// White, card-free column: heading → tabs → form → links.
  Widget _buildFormPane({required bool compact, bool showBadge = true}) {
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
                  if (showBadge) ...[
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: _LogoBadge(),
                    ),
                    const SizedBox(height: 28),
                  ],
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
                    style: textTheme.bodyLarge?.copyWith(
                      color: AppColors.textMuted,
                    ),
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
    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: ValueKey(_useEmployeeId ? 'login-employee' : 'login-email'),
              controller: _useEmployeeId ? _employeeIdCtrl : _emailCtrl,
              enabled: !_loading,
              keyboardType: _useEmployeeId
                  ? TextInputType.text
                  : TextInputType.emailAddress,
              textCapitalization: _useEmployeeId
                  ? TextCapitalization.characters
                  : TextCapitalization.none,
              textInputAction: TextInputAction.next,
              autofillHints: [
                _useEmployeeId ? AutofillHints.username : AutofillHints.email
              ],
              autocorrect: false,
              enableSuggestions: false,
              style: _fieldTextStyle,
              decoration: _fieldDecoration(
                _useEmployeeId ? 'Employee ID' : 'Email address',
                _useEmployeeId ? LucideIcons.user : LucideIcons.mail,
              ),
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
              style: _fieldTextStyle,
              decoration:
                  _fieldDecoration('Password', LucideIcons.lock).copyWith(
                suffixIcon: IconButton(
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                  onPressed: _loading
                      ? null
                      : () =>
                          setState(() => _obscurePassword = !_obscurePassword),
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

  Widget _buildFooter() {
    final mutedLink = TextButton.styleFrom(
      minimumSize: const Size(0, 44),
      foregroundColor: AppColors.textMuted,
      textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
    );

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
              onPressed: _loading
                  ? null
                  : () => Navigator.pushNamed(context, AppRoutes.signup),
              icon: const Icon(LucideIcons.smartphone, size: 16),
              label: const Text('Register with mobile number'),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                foregroundColor: _referenceDeepIndigo,
                textStyle:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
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
              onPressed: _loading
                  ? null
                  : () => Navigator.of(context)
                      .pushReplacementNamed(AppRoutes.publicJobs),
              icon: const Icon(LucideIcons.briefcase, size: 16),
              label: const Text('Job Portal'),
              style: mutedLink,
            ),
            TextButton.icon(
              onPressed: _loading
                  ? null
                  : () => Navigator.pushNamed(context, AppRoutes.adminLogin),
              icon: const Icon(LucideIcons.shieldCheck, size: 16),
              label: const Text('Admin Login'),
              style: mutedLink,
            ),
          ],
        ),
        const DeveloperCredit(),
      ],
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

  static InputDecoration _fieldDecoration(String label, IconData icon) =>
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
        fillColor: _referenceLavenderViolet.withValues(alpha: 0.08),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        errorMaxLines: 3,
        border: _border(Colors.transparent),
        enabledBorder: _border(Colors.transparent),
        disabledBorder: _border(Colors.transparent),
        focusedBorder: _border(_referenceDeepIndigo, 1.6),
        errorBorder: _border(AppColors.error),
        focusedErrorBorder: _border(AppColors.error, 1.6),
      );
}

// ─── Presentational widgets ───────────────────────────────────────────────────

/// Small rounded indigo square holding the logo (mobile only).
class _LogoBadge extends StatelessWidget {
  const _LogoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: _indigoGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: _referenceDeepIndigo.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      // The logo asset carries transparent padding; scale it up to fill.
      child: Transform.scale(
        scale: 1.35,
        child: Image.asset(
          _logoAsset,
          fit: BoxFit.contain,
          semanticLabel: 'Sherize',
        ),
      ),
    );
  }
}

/// Full-height indigo panel shown beside the form on wide screens.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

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
                    width: 160,
                    height: 160,
                    fit: BoxFit.contain,
                    semanticLabel: 'Sherize',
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

/// Flat underline tabs. `true` = Employee ID.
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
              for (final option in options) Expanded(child: _tab(option)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(bool employee) {
    final selected = employee == selectedEmployee;
    final color = selected ? _referenceDeepIndigo : AppColors.textMuted;

    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap:
            onChanged == null || selected ? null : () => onChanged!(employee),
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

/// Inline error: a slim indigo-free accent bar rather than a boxed card.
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

class _SignInButton extends StatelessWidget {
  const _SignInButton({required this.loading, required this.onPressed});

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
              _referenceDeepIndigo.withValues(alpha: alpha),
              _referenceBlueViolet.withValues(alpha: alpha),
              _referenceViolet.withValues(alpha: alpha),
            ],
          ),
          borderRadius: radius,
          boxShadow: loading
              ? const []
              : [
                  BoxShadow(
                    color: _referenceDeepIndigo.withValues(alpha: 0.25),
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