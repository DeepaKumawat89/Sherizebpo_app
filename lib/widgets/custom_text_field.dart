// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import '../core/constants/constants.dart';

// /// Production-grade text field with optional prefix, suffix,
// /// label, error text, and input formatters.
// class CustomTextField extends StatelessWidget {
//   final TextEditingController? controller;
//   final String? hintText;
//   final String? labelText;
//   final String? label;
//   final String? errorText;
//   final dynamic prefixIcon;
//   final Widget? prefix;
//   final Widget? suffixIcon;
//   final TextInputType keyboardType;
//   final bool obscureText;
//   final bool enabled;
//   final bool readOnly;
//   final bool autofocus;
//   final int? maxLength;
//   final List<TextInputFormatter>? inputFormatters;
//   final ValueChanged<String>? onChanged;
//   final FormFieldValidator<String>? validator;
//   final TextInputAction textInputAction;
//   final FocusNode? focusNode;
//   final int? maxLines;

//   const CustomTextField({
//     Key? key,
//     this.controller,
//     this.hintText,
//     this.labelText,
//     this.label,
//     this.errorText,
//     this.prefixIcon,
//     this.prefix,
//     this.suffixIcon,
//     this.keyboardType = TextInputType.text,
//     this.obscureText = false,
//     this.enabled = true,
//     this.readOnly = false,
//     this.autofocus = false,
//     this.maxLength,
//     this.inputFormatters,
//     this.onChanged,
//     this.validator,
//     this.textInputAction = TextInputAction.done,
//     this.focusNode,
//     this.maxLines = 1,
//   }) : super(key: key);

//   String? get _effectiveLabel => label ?? labelText;

//   Widget? _getEffectivePrefixIcon(BuildContext context) {
//     if (prefixIcon == null) return null;
//     if (prefixIcon is Widget) return prefixIcon as Widget;
//     if (prefixIcon is IconData) {
//       final isDark = Theme.of(context).brightness == Brightness.dark;
//       return Icon(
//         prefixIcon as IconData, 
//         size: 20, 
//         color: isDark ? Colors.white38 : AppColors.textMuted
//       );
//     }
//     return null;
//   }

//   @override
//   Widget build(BuildContext context) {
//     final isDark = Theme.of(context).brightness == Brightness.dark;

//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       mainAxisSize: MainAxisSize.min,
//       children: [
//         if (_effectiveLabel != null) ...[
//           Text(
//             _effectiveLabel!,
//             style: Theme.of(context).textTheme.labelSmall?.copyWith(
//               color: isDark ? Colors.white70 : AppColors.textBody,
//               fontSize: 13,
//               fontWeight: FontWeight.w500,
//             ),
//           ),
//           const SizedBox(height: AppSizes.sm),
//         ],
//         TextFormField(
//           controller: controller,
//           keyboardType: keyboardType,
//           obscureText: obscureText,
//           enabled: enabled,
//           readOnly: readOnly,
//           autofocus: autofocus,
//           maxLength: maxLength,
//           inputFormatters: inputFormatters,
//           onChanged: onChanged,
//           validator: validator,
//           textInputAction: textInputAction,
//           focusNode: focusNode,
//           maxLines: obscureText ? 1 : maxLines,
//           style: Theme.of(context).textTheme.bodyMedium?.copyWith(
//             color: isDark ? Colors.white : AppColors.textDark,
//             fontSize: 15,
//             fontWeight: FontWeight.w500,
//           ),
//           decoration: InputDecoration(
//             hintText: hintText,
//             hintStyle: TextStyle(
//               color: isDark ? Colors.white24 : AppColors.textPlaceholder,
//               fontSize: 15,
//               fontWeight: FontWeight.w400,
//             ),
//             errorText: errorText,
//             errorStyle: const TextStyle(
//               color: AppColors.error,
//               fontSize: 12,
//             ),
//             prefixIcon: _getEffectivePrefixIcon(context),
//             prefix: prefix,
//             suffixIcon: suffixIcon,
//             counterText: '',
//             filled: true,
//             fillColor: Theme.of(context).cardColor,
//             contentPadding: const EdgeInsets.symmetric(
//               horizontal: AppSizes.base,
//               vertical: AppSizes.base,
//             ),
//             border: OutlineInputBorder(
//               borderRadius: BorderRadius.circular(AppSizes.radiusMd),
//               borderSide: BorderSide.none,
//             ),
//             enabledBorder: OutlineInputBorder(
//               borderRadius: BorderRadius.circular(AppSizes.radiusMd),
//               borderSide: BorderSide.none,
//             ),
//             focusedBorder: OutlineInputBorder(
//               borderRadius: BorderRadius.circular(AppSizes.radiusMd),
//               borderSide:
//                   const BorderSide(color: AppColors.primary, width: 1.5),
//             ),
//             errorBorder: OutlineInputBorder(
//               borderRadius: BorderRadius.circular(AppSizes.radiusMd),
//               borderSide: const BorderSide(color: AppColors.error, width: 1),
//             ),
//             focusedErrorBorder: OutlineInputBorder(
//               borderRadius: BorderRadius.circular(AppSizes.radiusMd),
//               borderSide: const BorderSide(color: AppColors.error, width: 1.5),
//             ),
//           ),
//         ),
//       ],
//     );
//   }
// }

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/constants/constants.dart';

/// Text field with optional label, prefix, suffix, error text and formatters.
/// [prefixIcon] accepts an [IconData] or any [Widget].
class CustomTextField extends StatelessWidget {
  const CustomTextField({
    super.key,
    this.controller,
    this.hintText,
    this.labelText,
    this.label,
    this.errorText,
    this.prefixIcon,
    this.prefix,
    this.suffixIcon,
    this.keyboardType = TextInputType.text,
    this.obscureText = false,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.maxLength,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.validator,
    this.autovalidateMode,
    this.textInputAction = TextInputAction.done,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.focusNode,
    this.maxLines = 1,
  }) : assert(prefixIcon == null || prefixIcon is Widget || prefixIcon is IconData);

  final TextEditingController? controller;
  final String? hintText;
  final String? labelText;
  final String? label;
  final String? errorText;
  final Object? prefixIcon;
  final Widget? prefix;
  final Widget? suffixIcon;
  final TextInputType keyboardType;
  final bool obscureText;
  final bool enabled;
  final bool readOnly;
  final bool autofocus;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;
  final AutovalidateMode? autovalidateMode;
  final TextInputAction textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final FocusNode? focusNode;
  final int? maxLines;

  static final _radius = BorderRadius.circular(AppSizes.radiusMd);
  static final _noBorder =
      OutlineInputBorder(borderRadius: _radius, borderSide: BorderSide.none);
  static final _focusedBorder = _outline(AppColors.primary, 1.5);
  static final _errorBorder = _outline(AppColors.error, 1);
  static final _focusedErrorBorder = _outline(AppColors.error, 1.5);

  static OutlineInputBorder _outline(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: _radius,
        borderSide: BorderSide(color: color, width: width),
      );

  Widget? _buildPrefixIcon(bool isDark) => switch (prefixIcon) {
        final Widget widget => widget,
        final IconData icon => Icon(
            icon,
            size: 20,
            color: isDark ? Colors.white38 : AppColors.textMuted,
          ),
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final fieldLabel = label ?? labelText;
    final textColor = isDark ? Colors.white : AppColors.textDark;

    final field = Semantics(
      label: fieldLabel,
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscureText,
        autocorrect: !obscureText,
        enableSuggestions: !obscureText,
        enabled: enabled,
        readOnly: readOnly,
        autofocus: autofocus,
        maxLength: maxLength,
        inputFormatters: inputFormatters,
        onChanged: onChanged,
        onFieldSubmitted: onSubmitted,
        validator: validator,
        autovalidateMode: autovalidateMode,
        textInputAction: textInputAction,
        textCapitalization: textCapitalization,
        autofillHints: autofillHints,
        focusNode: focusNode,
        maxLines: obscureText ? 1 : maxLines,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: enabled ? textColor : textColor.withValues(alpha: 0.5),
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: isDark ? Colors.white24 : AppColors.textPlaceholder,
            fontSize: 15,
            fontWeight: FontWeight.w400,
          ),
          errorText: errorText,
          errorStyle: const TextStyle(color: AppColors.error, fontSize: 12),
          prefixIcon: _buildPrefixIcon(isDark),
          prefix: prefix,
          suffixIcon: suffixIcon,
          counterText: '',
          filled: true,
          fillColor: theme.cardColor,
          contentPadding: const EdgeInsets.all(AppSizes.base),
          border: _noBorder,
          enabledBorder: _noBorder,
          disabledBorder: _noBorder,
          focusedBorder: _focusedBorder,
          errorBorder: _errorBorder,
          focusedErrorBorder: _focusedErrorBorder,
        ),
      ),
    );

    if (fieldLabel == null) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Text(
            fieldLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              color: isDark ? Colors.white70 : AppColors.textBody,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: AppSizes.sm),
        field,
      ],
    );
  }
}