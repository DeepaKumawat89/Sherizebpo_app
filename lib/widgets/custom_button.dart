// import 'package:flutter/material.dart';
// import '../core/constants/constants.dart';
// import '../core/theme/app_decorations.dart';

// /// Production-grade button with loading state, icon support,
// /// gradient primary variant, and premium press animation.
// enum CustomButtonVariant { primary, outlined, text, success, danger }

// class CustomButton extends StatefulWidget {
//   final String label;
//   final VoidCallback? onPressed;
//   final bool isLoading;
//   final bool isDisabled;
//   final CustomButtonVariant variant;
//   final IconData? icon;
//   final double? width;
//   final double height;
//   final double? fontSize;

//   const CustomButton({
//     Key? key,
//     required this.label,
//     this.onPressed,
//     this.isLoading = false,
//     this.isDisabled = false,
//     this.variant = CustomButtonVariant.primary,
//     this.icon,
//     this.width,
//     this.height = AppSizes.buttonHeight,
//     this.fontSize,
//   }) : super(key: key);

//   @override
//   State<CustomButton> createState() => _CustomButtonState();
// }

// class _CustomButtonState extends State<CustomButton>
//     with SingleTickerProviderStateMixin {
//   late AnimationController _scaleCtrl;

//   @override
//   void initState() {
//     super.initState();
//     _scaleCtrl = AnimationController(
//       vsync: this,
//       duration: const Duration(milliseconds: 100),
//       lowerBound: 0.0,
//       upperBound: 0.03,
//     );
//   }

//   @override
//   void dispose() {
//     _scaleCtrl.dispose();
//     super.dispose();
//   }

//   bool get _effectiveDisabled =>
//       widget.isDisabled || widget.isLoading || widget.onPressed == null;

//   LinearGradient get _gradient {
//     switch (widget.variant) {
//       case CustomButtonVariant.success:
//         return AppDecorations.accentGradient;
//       case CustomButtonVariant.danger:
//         return AppDecorations.roseGradient;
//       default:
//         return AppDecorations.primaryGradient;
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     switch (widget.variant) {
//       case CustomButtonVariant.outlined:
//         return _buildOutlined();
//       case CustomButtonVariant.text:
//         return _buildText();
//       case CustomButtonVariant.primary:
//       case CustomButtonVariant.success:
//       case CustomButtonVariant.danger:
//         return _buildGradient();
//     }
//   }

//   Widget _buildGradient() {
//     final isDark = Theme.of(context).brightness == Brightness.dark;
    
//     return AnimatedBuilder(
//       animation: _scaleCtrl,
//       builder: (context, child) {
//         final scale = 1.0 - _scaleCtrl.value;
//         return Transform.scale(
//           scale: scale,
//           child: child,
//         );
//       },
//       child: GestureDetector(
//         onTapDown: _effectiveDisabled ? null : (_) => _scaleCtrl.forward(),
//         onTapUp: _effectiveDisabled ? null : (_) => _scaleCtrl.reverse(),
//         onTapCancel: _effectiveDisabled ? null : () => _scaleCtrl.reverse(),
//         child: Container(
//           width: widget.width ?? double.infinity,
//           height: widget.height,
//           decoration: BoxDecoration(
//             gradient: _effectiveDisabled
//                 ? LinearGradient(
//                     colors: isDark 
//                         ? [Colors.white.withValues(alpha: 0.05), Colors.white.withValues(alpha: 0.1)]
//                         : [AppColors.surfaceVariant, AppColors.border],
//                   )
//                 : _gradient,
//             borderRadius: BorderRadius.circular(AppSizes.radiusMd),
//             boxShadow: _effectiveDisabled || isDark
//                 ? null
//                 : AppDecorations.primaryShadow(alpha: 0.2),
//           ),
//           child: Material(
//             color: Colors.transparent,
//             borderRadius: BorderRadius.circular(AppSizes.radiusMd),
//             child: InkWell(
//               borderRadius: BorderRadius.circular(AppSizes.radiusMd),
//               onTap: _effectiveDisabled ? null : widget.onPressed,
//               child: Center(
//                 child: _buildChild(
//                   _effectiveDisabled 
//                       ? (isDark ? Colors.white24 : AppColors.textPlaceholder) 
//                       : Colors.white,
//                 ),
//               ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildOutlined() {
//     final isDark = Theme.of(context).brightness == Brightness.dark;
//     final primaryColor = isDark ? AppColors.primaryLight : AppColors.primary;

//     return SizedBox(
//       width: widget.width ?? double.infinity,
//       height: widget.height,
//       child: OutlinedButton(
//         onPressed: _effectiveDisabled ? null : widget.onPressed,
//         style: OutlinedButton.styleFrom(
//           side: BorderSide(
//             color: _effectiveDisabled
//                 ? (isDark ? Colors.white12 : AppColors.border)
//                 : primaryColor.withValues(alpha: 0.5),
//             width: 1.5,
//           ),
//           shape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(AppSizes.radiusMd),
//           ),
//           foregroundColor: primaryColor,
//           backgroundColor: isDark 
//               ? Colors.white.withValues(alpha: 0.02)
//               : AppColors.primarySoft.withValues(alpha: 0.3),
//         ),
//         child: _buildChild(
//           _effectiveDisabled 
//               ? (isDark ? Colors.white12 : AppColors.textPlaceholder) 
//               : primaryColor,
//         ),
//       ),
//     );
//   }

//   Widget _buildText() {
//     final isDark = Theme.of(context).brightness == Brightness.dark;
//     final primaryColor = isDark ? AppColors.primaryLight : AppColors.primary;

//     return TextButton(
//       onPressed: _effectiveDisabled ? null : widget.onPressed,
//       child: _buildChild(
//         _effectiveDisabled 
//             ? (isDark ? Colors.white12 : AppColors.textPlaceholder) 
//             : primaryColor,
//       ),
//     );
//   }

//   Widget _buildChild(Color color) {
//     if (widget.isLoading) {
//       return SizedBox(
//         width: 22,
//         height: 22,
//         child: CircularProgressIndicator(
//           color: color,
//           strokeWidth: 2.5,
//         ),
//       );
//     }

//     final textStyle = TextStyle(
//       color: color,
//       fontSize: widget.fontSize ?? 15,
//       fontWeight: FontWeight.w600,
//       letterSpacing: 0.1,
//     );

//     if (widget.icon != null) {
//       return Row(
//         mainAxisSize: MainAxisSize.min,
//         mainAxisAlignment: MainAxisAlignment.center,
//         children: [
//           Icon(widget.icon, size: AppSizes.iconMd, color: color),
//           const SizedBox(width: AppSizes.sm),
//           Flexible(
//             child: Text(
//               widget.label,
//               maxLines: 1,
//               overflow: TextOverflow.ellipsis,
//               style: textStyle,
//             ),
//           ),
//         ],
//       );
//     }

//     return Text(
//       widget.label,
//       maxLines: 1,
//       overflow: TextOverflow.ellipsis,
//       style: textStyle,
//     );
//   }
// }

import 'package:flutter/material.dart';
import '../core/constants/constants.dart';
import '../core/theme/app_decorations.dart';

enum CustomButtonVariant { primary, outlined, text, success, danger }

/// Production-grade button with loading state, icon support,
/// gradient primary variant, and press animation.
///
/// - Loading keeps the active look (spinner on the normal background) and
///   blocks taps; the button never changes size while loading.
/// - Height is a *minimum*, so large system font sizes grow the button
///   instead of clipping the label.
/// - Exposes proper button semantics for screen readers.
class CustomButton extends StatefulWidget {
  const CustomButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.variant = CustomButtonVariant.primary,
    this.icon,
    this.width,
    this.height = AppSizes.buttonHeight,
    this.fontSize,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isDisabled;
  final CustomButtonVariant variant;
  final IconData? icon;
  final double? width;
  final double height;
  final double? fontSize;

  @override
  State<CustomButton> createState() => _CustomButtonState();
}

class _CustomButtonState extends State<CustomButton>
    with SingleTickerProviderStateMixin {
  static const double _pressDepth = 0.03;

  late final AnimationController _scaleCtrl;

  @override
  void initState() {
    super.initState();
    _scaleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      lowerBound: 0.0,
      upperBound: _pressDepth,
    );
  }

  @override
  void didUpdateWidget(covariant CustomButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the button becomes non-interactive mid-press, never stay shrunk.
    if (!_isInteractive && _scaleCtrl.value > 0) _scaleCtrl.reverse();
  }

  @override
  void dispose() {
    _scaleCtrl.dispose();
    super.dispose();
  }

  /// Can the user tap right now?
  bool get _isInteractive =>
      !widget.isDisabled && !widget.isLoading && widget.onPressed != null;

  /// Should it be drawn in the grey "disabled" style?
  /// Loading is NOT disabled-looking: it keeps the normal colours.
  bool get _looksDisabled => widget.isDisabled || widget.onPressed == null;

  LinearGradient get _gradient {
    switch (widget.variant) {
      case CustomButtonVariant.success:
        return AppDecorations.accentGradient;
      case CustomButtonVariant.danger:
        return AppDecorations.roseGradient;
      case CustomButtonVariant.primary:
      case CustomButtonVariant.outlined:
      case CustomButtonVariant.text:
        return AppDecorations.primaryGradient;
    }
  }

  void _setPressed(bool pressed) {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    pressed ? _scaleCtrl.forward() : _scaleCtrl.reverse();
  }

  @override
  Widget build(BuildContext context) {
    switch (widget.variant) {
      case CustomButtonVariant.outlined:
        return _buildOutlined();
      case CustomButtonVariant.text:
        return _buildText();
      case CustomButtonVariant.primary:
      case CustomButtonVariant.success:
      case CustomButtonVariant.danger:
        return _buildGradient();
    }
  }

  Widget _buildGradient() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(AppSizes.radiusMd);
    final disabledStyle = _looksDisabled;

    final contentColor = disabledStyle
        ? (isDark ? Colors.white24 : AppColors.textPlaceholder)
        : Colors.white;

    return Semantics(
      button: true,
      enabled: _isInteractive,
      label: widget.label,
      value: widget.isLoading ? 'Loading' : null,
      excludeSemantics: true,
      onTap: _isInteractive ? widget.onPressed : null,
      child: AnimatedBuilder(
        animation: _scaleCtrl,
        builder: (context, child) =>
            Transform.scale(scale: 1.0 - _scaleCtrl.value, child: child),
        child: Container(
          width: widget.width ?? double.infinity,
          constraints: BoxConstraints(minHeight: widget.height),
          decoration: BoxDecoration(
            gradient: disabledStyle
                ? LinearGradient(
                    colors: isDark
                        ? [
                            Colors.white.withValues(alpha: 0.05),
                            Colors.white.withValues(alpha: 0.1),
                          ]
                        : [AppColors.surfaceVariant, AppColors.border],
                  )
                : _gradient,
            borderRadius: radius,
            boxShadow: disabledStyle || isDark
                ? null
                : AppDecorations.primaryShadow(alpha: 0.2),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: _isInteractive ? widget.onPressed : null,
              // Press animation driven by InkWell itself. A parent
              // GestureDetector loses the tap to InkWell, so its
              // onTapDown/onTapUp fire unreliably.
              onHighlightChanged: _isInteractive ? _setPressed : null,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Center(
                  heightFactor: 1,
                  child: _buildChild(contentColor),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOutlined() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.primaryLight : AppColors.primary;
    final disabledStyle = _looksDisabled;

    final background = isDark
        ? Colors.white.withValues(alpha: 0.02)
        : AppColors.primarySoft.withValues(alpha: 0.3);

    final contentColor = disabledStyle
        ? (isDark ? Colors.white12 : AppColors.textPlaceholder)
        : primaryColor;

    return OutlinedButton(
      onPressed: _isInteractive ? widget.onPressed : null,
      style: OutlinedButton.styleFrom(
        minimumSize: Size(widget.width ?? double.infinity, widget.height),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        side: BorderSide(
          color: disabledStyle
              ? (isDark ? Colors.white12 : AppColors.border)
              : primaryColor.withValues(alpha: 0.5),
          width: 1.5,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        ),
        foregroundColor: primaryColor,
        backgroundColor: background,
        // Keep the same look while loading (button is disabled then).
        disabledBackgroundColor: disabledStyle ? null : background,
      ),
      child: _buildChild(contentColor),
    );
  }

  Widget _buildText() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.primaryLight : AppColors.primary;

    final contentColor = _looksDisabled
        ? (isDark ? Colors.white12 : AppColors.textPlaceholder)
        : primaryColor;

    return TextButton(
      onPressed: _isInteractive ? widget.onPressed : null,
      style: widget.width != null
          ? TextButton.styleFrom(minimumSize: Size(widget.width!, 48))
          : null,
      child: _buildChild(contentColor),
    );
  }

  /// Label/icon, or the label hidden-but-laid-out plus a spinner on top
  /// while loading, so the button keeps its exact size.
  Widget _buildChild(Color color) {
    final content = _buildContent(color);
    if (!widget.isLoading) return content;

    return Stack(
      alignment: Alignment.center,
      children: [
        Visibility(
          visible: false,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: content,
        ),
        SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            color: color,
            strokeWidth: 2.5,
          ),
        ),
      ],
    );
  }

  Widget _buildContent(Color color) {
    final textStyle = TextStyle(
      color: color,
      fontSize: widget.fontSize ?? 15,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
    );

    final text = Text(
      widget.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: textStyle,
    );

    if (widget.icon == null) return text;

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(widget.icon, size: AppSizes.iconMd, color: color),
        const SizedBox(width: AppSizes.sm),
        Flexible(child: text),
      ],
    );
  }
}