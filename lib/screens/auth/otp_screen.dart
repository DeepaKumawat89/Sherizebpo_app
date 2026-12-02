import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants/constants.dart';
import '../../core/theme/app_decorations.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../routes.dart';
import '../../services/auth_service.dart';
import '../../services/verification_service.dart';
import '../../widgets/custom_button.dart';

/// Shared phone and email OTP screen with 6-digit input, countdown timer,
/// resend functionality, and mode-specific success navigation.
class OtpScreen extends StatefulWidget {
  const OtpScreen({
    super.key,
    this.phone,
    this.email,
    this.fullName,
    this.password,
    this.verificationId,
    this.embedded = false,
  });

  final String? phone;
  final String? email;
  final String? fullName;
  final String? password;
  final String? verificationId;
  final bool embedded;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  static const int _otpLength = AppConstants.otpLength;
  static const int _emailResendSeconds = 60;
  static const int _phoneResendSeconds = 30;

  final VerificationService _verificationService = VerificationService();
  final List<TextEditingController> _controllers =
      List.generate(_otpLength, (_) => TextEditingController());
  final List<FocusNode> _focusNodes =
      List.generate(_otpLength, (_) => FocusNode());

  // Timer ticks only rebuild the resend section, not the whole screen.
  final ValueNotifier<int> _resendSeconds = ValueNotifier<int>(0);
  Timer? _resendTimer;

  bool _isLoading = false;
  bool _isResending = false;
  bool _navigating = false;
  String? _verificationId;
  String? _errorText;

  bool get _isEmailVerification => widget.email?.isNotEmpty == true;
  String get _otpValue => _controllers.map((c) => c.text).join();
  bool get _isOtpComplete => _otpValue.length == _otpLength;

  Map<String, dynamic>? get _routeArgs {
    final args = ModalRoute.of(context)?.settings.arguments;
    return args is Map<String, dynamic> ? args : null;
  }

  @override
  void initState() {
    super.initState();
    _startResendTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNodes.first.requestFocus();
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _resendSeconds.dispose();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  // ─── Resend timer ───────────────────────────────────────────

  void _startResendTimer() {
    _resendTimer?.cancel();
    _resendSeconds.value =
        _isEmailVerification ? _emailResendSeconds : _phoneResendSeconds;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendSeconds.value > 0) _resendSeconds.value--;
      if (_resendSeconds.value == 0) timer.cancel();
    });
  }

  // ─── OTP input ──────────────────────────────────────────────

  void _clearOtp() {
    for (final c in _controllers) {
      c.clear();
    }
    _focusNodes.first.requestFocus();
  }

  void _onDigitChanged(String value, int index) {
    setState(() => _errorText = null);

    // OS autofill / paste delivers the whole code to the first box.
    if (value.length > 1) {
      final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.isNotEmpty) {
        for (int i = 0; i < _otpLength; i++) {
          _controllers[i].text = i < digits.length ? digits[i] : '';
        }
        _focusNodes[math.min(digits.length, _otpLength - 1)].requestFocus();
        if (_isOtpComplete) {
          FocusScope.of(context).unfocus();
          _onVerify();
        }
        return;
      }
    }

    if (value.length == 1 && index < _otpLength - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }

    if (_isOtpComplete) FocusScope.of(context).unfocus();
  }

  // ─── Verify ─────────────────────────────────────────────────

  Future<void> _onVerify() async {
    if (_isLoading || _isResending) return;

    if (!_isOtpComplete) {
      setState(() => _errorText = 'Please enter all $_otpLength digits');
      return;
    }

    final email = widget.email;
    final fullName = widget.fullName?.trim() ?? '';
    final password = widget.password ?? '';

    if (_isEmailVerification && (fullName.isEmpty || password.isEmpty)) {
      setState(() {
        _errorText = 'Setup details expired. Go back and enter them again.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    final String? errorMsg;
    if (_isEmailVerification) {
      errorMsg = await _verificationService.verifyEmailOtp(
        _otpValue,
        email!,
        fullName: widget.fullName!,
        password: password,
      );
    } else {
      final verificationId = _verificationId ??
          widget.verificationId ??
          _routeArgs?['verificationId'] as String?;
      errorMsg = await context.read<AuthService>().verifyOtp(
            smsCode: _otpValue,
            verificationId: verificationId,
          );
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (errorMsg == null) {
      _onVerified();
    } else {
      setState(() => _errorText = errorMsg);
      if (_isEmailVerification) _clearOtp();
    }
  }

  void _onVerified() {
    if (!mounted || _navigating) return;
    _navigating = true;
    Navigator.pushNamedAndRemoveUntil(
      context,
      _isEmailVerification ? AppRoutes.dashboard : AppRoutes.verifyGate,
      (_) => false,
    );
  }

  // ─── Resend ─────────────────────────────────────────────────

  Future<void> _onResend() async {
    if (_resendSeconds.value > 0 || _isLoading || _isResending) return;
    _isEmailVerification ? await _resendEmailOtp() : await _resendPhoneOtp();
  }

  Future<void> _resendEmailOtp() async {
    final email = widget.email!;
    setState(() {
      _isResending = true;
      _errorText = null;
    });
    _clearOtp();

    final error = await context.read<AuthService>().sendEmailVerification(email);
    if (!mounted) return;

    setState(() {
      _isResending = false;
      if (error != null) _errorText = error;
    });
    if (error == null) {
      _startResendTimer();
      SnackBarUtils.showSuccess('A new verification code was sent to $email.');
    }
  }

  Future<void> _resendPhoneOtp() async {
    final phone = widget.phone ?? _routeArgs?['phone'] as String?;
    if (phone == null || phone.isEmpty) {
      setState(() => _errorText = 'Go back and enter your phone number again.');
      return;
    }

    setState(() {
      _isResending = true;
      _errorText = null;
    });
    _clearOtp();

    try {
      await context.read<AuthService>().sendOtp(
        phone,
        onVerified: _onVerified,
        onCodeSent: (verificationId) {
          if (!mounted) return;
          setState(() {
            _verificationId = verificationId;
            _isResending = false;
          });
          _startResendTimer();
          SnackBarUtils.showSuccess(
              'A new OTP has been sent. Use the latest SMS.');
        },
        onError: (error) {
          if (!mounted) return;
          setState(() {
            _isResending = false;
            _errorText = error;
          });
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isResending = false;
        _errorText = 'Could not resend OTP. Please try again.';
      });
    }
  }

  // ─── Navigation ─────────────────────────────────────────────

  void _handleBack() {
    if (widget.embedded) {
      Navigator.of(context).pop();
    } else if (_isEmailVerification) {
      Navigator.pushReplacementNamed(
        context,
        AppRoutes.email,
        arguments: {'email': widget.email},
      );
    } else {
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
    }
  }

  // ─── Build ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.embedded ? Colors.white : AppColors.background;
    final destination = widget.email ??
        widget.phone ??
        _routeArgs?['phone'] as String? ??
        '${AppConstants.countryCode} XXXXX XXXXX';
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: widget.embedded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          backgroundColor: bgColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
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
            onPressed: _handleBack,
          ),
          title: Text(
            _isEmailVerification ? 'Verify Email' : 'Verify OTP',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.screenPaddingH,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSizes.xl),
                    const Center(child: _LockIcon()),
                    const SizedBox(height: AppSizes.xl),
                    Center(
                      child: Text(
                        'Enter Verification Code',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineMedium,
                      ),
                    ),
                    const SizedBox(height: AppSizes.md),
                    Center(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(
                              text: 'We\'ve sent a $_otpLength-digit code to\n',
                            ),
                            TextSpan(
                              text: destination,
                              style: const TextStyle(
                                color: AppColors.textDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.textMuted,
                          height: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSizes.xxxl),
                    AutofillGroup(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List.generate(
                          _otpLength,
                          (index) => _OtpBox(
                            index: index,
                            controller: _controllers[index],
                            focusNode: _focusNodes[index],
                            hasError: _errorText != null,
                            onChanged: (v) => _onDigitChanged(v, index),
                          ),
                        ),
                      ),
                    ),
                    if (_errorText != null) ...[
                      const SizedBox(height: AppSizes.md),
                      _ErrorBanner(message: _errorText!),
                    ],
                    const SizedBox(height: AppSizes.xxxl),
                    CustomButton(
                      label: 'Verify',
                      onPressed: _onVerify,
                      isLoading: _isLoading,
                      isDisabled: !_isOtpComplete || _isResending,
                    ),
                    const SizedBox(height: AppSizes.xxl),
                    Center(
                      child: _ResendSection(
                        seconds: _resendSeconds,
                        isBusy: _isLoading || _isResending,
                        isResending: _isResending,
                        onResend: _onResend,
                      ),
                    ),
                    const SizedBox(height: AppSizes.xxxl),
                    const _SecurityNote(),
                    const SizedBox(height: AppSizes.xxl),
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

// ─── Sub-widgets ──────────────────────────────────────────────

class _LockIcon extends StatelessWidget {
  const _LockIcon();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutBack,
      builder: (context, value, child) =>
          Transform.scale(scale: value, child: child),
      child: SizedBox(
        width: 112,
        height: 112,
        child: Stack(
          alignment: Alignment.center,
          children: [
            _halo(112, 0.06),
            _halo(88, 0.10),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: AppDecorations.primaryGradient,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(
                LucideIcons.shieldCheck,
                size: 28,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _halo(double size, double alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.primary.withValues(alpha: alpha),
        ),
      );
}

class _OtpBox extends StatelessWidget {
  const _OtpBox({
    required this.index,
    required this.controller,
    required this.focusNode,
    required this.hasError,
    required this.onChanged,
  });

  final int index;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool hasError;
  final ValueChanged<String> onChanged;

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    final isFilled = controller.text.isNotEmpty;
    final isFocused = focusNode.hasFocus;

    return Container(
      width: 52,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        boxShadow: isFocused && !hasError
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.22),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        // First box accepts the full code so one-time-code autofill works.
        maxLength: index == 0 ? AppConstants.otpLength : 1,
        autofillHints: index == 0 ? const [AutofillHints.oneTimeCode] : null,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w800,
            ),
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: isFilled ? AppColors.surfaceVariant : AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(vertical: AppSizes.base),
          border: _border(
            hasError
                ? AppColors.error
                : (isFocused ? AppColors.primary : AppColors.border),
            isFocused ? 2.0 : 1.5,
          ),
          enabledBorder: _border(
            hasError
                ? AppColors.error
                : (isFilled
                    ? AppColors.primary.withValues(alpha: 0.5)
                    : AppColors.border),
            1.5,
          ),
          focusedBorder: _border(
            hasError ? AppColors.error : AppColors.primary,
            2.0,
          ),
        ),
        onChanged: onChanged,
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(LucideIcons.alertCircle,
                size: 16, color: AppColors.error),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.error,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResendSection extends StatelessWidget {
  const _ResendSection({
    required this.seconds,
    required this.isBusy,
    required this.isResending,
    required this.onResend,
  });

  final ValueListenable<int> seconds;
  final bool isBusy;
  final bool isResending;
  final VoidCallback onResend;

  String _format(int total) {
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: seconds,
      builder: (context, value, _) {
        if (value == 0) {
          return TextButton(
            onPressed: isBusy ? null : onResend,
            child: Text(
              isResending ? 'Sending OTP...' : 'Resend OTP',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.clock,
                  size: 14, color: AppColors.textPlaceholder),
              const SizedBox(width: 6),
              Text(
                'Resend code in ${_format(value)}',
                style: const TextStyle(
                  color: AppColors.textPlaceholder,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SecurityNote extends StatelessWidget {
  const _SecurityNote();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(LucideIcons.shield, size: 14, color: AppColors.textLight),
        SizedBox(width: AppSizes.xs),
        Text(
          'Your data is encrypted and secure',
          style: TextStyle(color: AppColors.textLight, fontSize: 11.5),
        ),
      ],
    );
  }
}