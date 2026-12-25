import 'package:flutter/material.dart';

import '../../core/constants/constants.dart';

/// Wraps a [TextFormField] so validation errors render as a compact label on
/// the top border edge instead of below the field, while keeping the red
/// [InputDecoration.errorBorder] active.
class AuthFieldBorderError extends StatefulWidget {
  const AuthFieldBorderError({
    super.key,
    required this.validator,
    required this.builder,
    this.resetVersion = 0,
  });

  final FormFieldValidator<String>? validator;
  final Widget Function(
    BuildContext context,
    GlobalKey<FormFieldState<String>> fieldKey,
    FormFieldValidator<String>? validator,
    VoidCallback clearError,
  ) builder;
  final int resetVersion;

  @override
  State<AuthFieldBorderError> createState() => _AuthFieldBorderErrorState();
}

class _AuthFieldBorderErrorState extends State<AuthFieldBorderError> {
  final _fieldKey = GlobalKey<FormFieldState<String>>();
  String? _errorText;
  bool _isClearingError = false;

  @override
  void didUpdateWidget(covariant AuthFieldBorderError oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetVersion != widget.resetVersion && _errorText != null) {
      _errorText = null;
    }
  }

  void _clearError() {
    final hasFieldError = _fieldKey.currentState?.hasError ?? false;
    if (_errorText == null && !hasFieldError) return;
    if (_errorText != null) {
      setState(() => _errorText = null);
    }
    if (hasFieldError) {
      _isClearingError = true;
      _fieldKey.currentState?.validate();
      _isClearingError = false;
    }
  }

  String? _handleValidate(String? value) {
    if (_isClearingError) return null;
    final result = widget.validator?.call(value);
    if (_errorText != result) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _errorText != result) {
          setState(() => _errorText = result);
        }
      });
    }
    // Non-empty sentinel triggers InputDecorator's errorBorder while
    // errorStyle (fontSize: 0, height: 0) suppresses subtext below the field.
    return result == null ? null : '\u200B';
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.builder(
          context,
          _fieldKey,
          widget.validator == null ? null : _handleValidate,
          _clearError,
        ),
        if (_errorText != null)
          Positioned(
            top: -7,
            left: 24,
            right: 18,
            child: IgnorePointer(
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 0.5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _errorText!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.errorDark,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
