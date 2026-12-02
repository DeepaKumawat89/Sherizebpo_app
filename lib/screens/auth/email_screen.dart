import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants/constants.dart';
import '../../core/theme/app_decorations.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../routes.dart';
import '../../services/auth_service.dart';
import '../../widgets/custom_button.dart';

final RegExp _emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');

const TextStyle _fieldTextStyle = TextStyle(
  fontSize: 15,
  fontWeight: FontWeight.w600,
  color: AppColors.textDark,
);

const TextStyle _hintStyle = TextStyle(
  color: AppColors.textPlaceholder,
  fontWeight: FontWeight.w400,
);

OutlineInputBorder _border(Color color, [double width = 1]) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSizes.radiusLg),
      borderSide: BorderSide(color: color, width: width),
    );

final OutlineInputBorder _defaultBorder = _border(AppColors.border);
final OutlineInputBorder _focusedBorder = _border(AppColors.primary, 2);
final OutlineInputBorder _errorBorder = _border(AppColors.error);
final OutlineInputBorder _focusedErrorBorder = _border(AppColors.error, 2);

final Color _iconHaloColor = AppColors.primary.withValues(alpha: 0.08);
final List<BoxShadow> _iconShadow = [
  BoxShadow(
    color: AppColors.primary.withValues(alpha: 0.32),
    blurRadius: 16,
    offset: const Offset(0, 6),
  ),
];

InputDecoration _fieldDecoration({
  required String hintText,
  required IconData icon,
  Widget? suffixIcon,
}) =>
    InputDecoration(
      hintText: hintText,
      hintStyle: _hintStyle,
      filled: true,
      fillColor: AppColors.surfaceElevated,
      prefixIcon: Icon(icon, size: 19, color: AppColors.primary),
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSizes.md,
        vertical: 17,
      ),
      border: _defaultBorder,
      enabledBorder: _defaultBorder,
      focusedBorder: _focusedBorder,
      errorBorder: _errorBorder,
      focusedErrorBorder: _focusedErrorBorder,
    );

class EmailScreen extends StatefulWidget {
  const EmailScreen({super.key});

  @override
  State<EmailScreen> createState() => _EmailScreenState();
}

class _EmailScreenState extends State<EmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _emailController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _logout() {
    context.read<AuthService>().logout();
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
  }

  Future<void> _sendVerification() async {
    if (_isLoading) return; // prevent double submit
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final fullName = _nameController.text.trim();
    final password = _passwordController.text;
    final email = _emailController.text.trim();
    final authService = context.read<AuthService>();

    String? error;
    try {
      error = await authService.sendEmailVerification(email);
    } catch (_) {
      error = 'Something went wrong. Please try again.';
    }

    if (error == null) {
      if (!mounted) return;
      Navigator.pushReplacementNamed(
        context,
        AppRoutes.otp,
        arguments: {
          'email': email,
          'fullName': fullName,
          'password': password,
        },
      );
    } else {
      SnackBarUtils.showError(error);

      // Dead session: send the user back to login.
      if (error.contains('Session expired') || error.contains('signed in')) {
        await Future.delayed(const Duration(seconds: 2));
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.login,
          (_) => false,
        );
      }
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _logout();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(AppSizes.radiusMd),
              ),
              child: const Icon(
                LucideIcons.arrowLeft,
                size: 20,
                color: AppColors.textDark,
              ),
            ),
            onPressed: _logout,
          ),
        ),
        body: SafeArea(
          // Fills the viewport so the button pins to the bottom, and scrolls
          // when the keyboard or content needs more room.
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.screenPaddingH,
                ),
                sliver: SliverFillRemaining(
                  hasScrollBody: false,
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: AppSizes.md),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: _HeaderIcon(),
                        ),
                        const SizedBox(height: AppSizes.lg),
                        Text(
                          'Complete your profile',
                          style: textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: AppSizes.sm),
                        Text(
                          'Set up your employee account and verify your email address.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.textMuted,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: AppSizes.xxxl),
                        _FieldGroup(
                          label: 'Full Name',
                          child: TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            style: _fieldTextStyle,
                            decoration: _fieldDecoration(
                              hintText: 'Enter your full name',
                              icon: LucideIcons.user,
                            ),
                            validator: _validateName,
                          ),
                        ),
                        const SizedBox(height: AppSizes.lg),
                        _FieldGroup(
                          label: 'Set Password',
                          child: _PasswordFormField(
                            controller: _passwordController,
                            hintText: 'Minimum 6 characters',
                            showTooltip: 'Show password',
                            hideTooltip: 'Hide password',
                            validator: _validatePassword,
                          ),
                        ),
                        const SizedBox(height: AppSizes.lg),
                        _FieldGroup(
                          label: 'Confirm Password',
                          child: _PasswordFormField(
                            controller: _confirmPasswordController,
                            hintText: 'Re-enter your password',
                            showTooltip: 'Show password confirmation',
                            hideTooltip: 'Hide password confirmation',
                            validator: _validateConfirmation,
                          ),
                        ),
                        const SizedBox(height: AppSizes.lg),
                        _FieldGroup(
                          label: 'Email Address',
                          child: TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.email],
                            style: _fieldTextStyle,
                            decoration: _fieldDecoration(
                              hintText: 'e.g. name@example.com',
                              icon: LucideIcons.mail,
                            ),
                            validator: _validateEmail,
                            onFieldSubmitted: (_) => _sendVerification(),
                          ),
                        ),
                        const Spacer(),
                        const SizedBox(height: AppSizes.xl),
                        CustomButton(
                          label: 'Send Verification Code',
                          onPressed: _sendVerification,
                          isLoading: _isLoading,
                          isDisabled: _isLoading,
                        ),
                        const SizedBox(height: AppSizes.xxxl),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Validators ───────────────────────────────────────────────────────────

  String? _validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Please enter your full name';
    if (name.length < 2) return 'Please enter a valid full name';
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Please set a password';
    if (value.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  String? _validateConfirmation(String? value) {
    if (value == null || value.isEmpty) return 'Please confirm your password';
    if (value != _passwordController.text) return 'Passwords do not match';
    return null;
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Please enter your email address';
    if (!_emailRegex.hasMatch(email)) {
      return 'Please enter a valid email address';
    }
    return null;
  }
}

// ─── Presentational widgets ──────────────────────────────────────────────────

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 92,
      height: 92,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _iconHaloColor,
            ),
          ),
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: AppDecorations.primaryGradient,
              borderRadius: BorderRadius.circular(18),
              boxShadow: _iconShadow,
            ),
            child: const Icon(LucideIcons.mail, size: 26, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// Label above a form field.
class _FieldGroup extends StatelessWidget {
  const _FieldGroup({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: AppColors.textLabel,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: AppSizes.sm),
        child,
      ],
    );
  }
}

/// Password field that owns its visibility state, so toggling the eye icon
/// rebuilds only this field instead of the whole screen.
class _PasswordFormField extends StatefulWidget {
  const _PasswordFormField({
    required this.controller,
    required this.hintText,
    required this.showTooltip,
    required this.hideTooltip,
    required this.validator,
  });

  final TextEditingController controller;
  final String hintText;
  final String showTooltip;
  final String hideTooltip;
  final FormFieldValidator<String> validator;

  @override
  State<_PasswordFormField> createState() => _PasswordFormFieldState();
}

class _PasswordFormFieldState extends State<_PasswordFormField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.newPassword],
      style: _fieldTextStyle,
      decoration: _fieldDecoration(
        hintText: widget.hintText,
        icon: LucideIcons.lock,
        suffixIcon: IconButton(
          tooltip: _obscure ? widget.showTooltip : widget.hideTooltip,
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(
            _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
            size: 19,
            color: AppColors.textMuted,
          ),
        ),
      ),
      validator: widget.validator,
    );
  }
}