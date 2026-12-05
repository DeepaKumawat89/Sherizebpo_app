// import 'package:flutter/material.dart';

// import '../core/constants/constants.dart';

// class CustomPopupMenuItem<T> {
//   const CustomPopupMenuItem({
//     required this.value,
//     required this.label,
//   });

//   final T value;
//   final String label;
// }

// class CustomPopupMenuFormField<T> extends FormField<T> {
//   CustomPopupMenuFormField({
//     super.key,
//     required List<CustomPopupMenuItem<T>> items,
//     T? initialValue,
//     InputDecoration? decoration,
//     TextStyle? style,
//     ValueChanged<T?>? onChanged,
//     FormFieldValidator<T>? validator,
//     bool enabled = true,
//     String? hintText,
//   }) : super(
//           initialValue: initialValue,
//           validator: validator,
//           enabled: enabled,
//           builder: (field) => _CustomPopupMenuFieldBody<T>(
//             field: field,
//             items: items,
//             decoration: decoration ?? const InputDecoration(),
//             style: style,
//             onChanged: onChanged,
//             hintText: hintText,
//             isEnabled: enabled,
//           ),
//         );
// }

// class _CustomPopupMenuFieldBody<T> extends StatelessWidget {
//   const _CustomPopupMenuFieldBody({
//     required this.field,
//     required this.items,
//     required this.decoration,
//     required this.style,
//     required this.onChanged,
//     required this.hintText,
//     required this.isEnabled,
//   });

//   final FormFieldState<T> field;
//   final List<CustomPopupMenuItem<T>> items;
//   final InputDecoration decoration;
//   final TextStyle? style;
//   final ValueChanged<T?>? onChanged;
//   final String? hintText;
//   final bool isEnabled;

//   Future<void> _openMenu(BuildContext context) async {
//     if (!isEnabled || items.isEmpty) return;

//     final renderBox = context.findRenderObject() as RenderBox;
//     final offset = renderBox.localToGlobal(Offset.zero);
//     final size = renderBox.size;
//     final screenSize = MediaQuery.sizeOf(context);
//     final menuWidth =
//         size.width.clamp(180.0, screenSize.width - 32.0).toDouble();
//     final menuHeight =
//         (items.length * 52.0).clamp(52.0, screenSize.height * 0.55).toDouble();
//     final top = offset.dy + size.height + AppSizes.xs;
//     final menuTop = top + menuHeight <= screenSize.height - AppSizes.base
//         ? top
//         : (offset.dy - menuHeight - AppSizes.xs)
//             .clamp(AppSizes.base, screenSize.height - menuHeight - AppSizes.base)
//             .toDouble();
//     final bottom = screenSize.height - menuTop;

//     final selected = await showMenu<T>(
//       context: context,
//       position: RelativeRect.fromLTRB(
//         offset.dx,
//         menuTop,
//         screenSize.width - offset.dx - menuWidth,
//         bottom,
//       ),
//       constraints: BoxConstraints(
//         minWidth: menuWidth,
//         maxWidth: menuWidth,
//         maxHeight: menuHeight,
//       ),
//       elevation: 10,
//       color: Theme.of(context).cardColor,
//       shadowColor: Theme.of(context).shadowColor.withValues(alpha: 0.2),
//       shape: RoundedRectangleBorder(
//         borderRadius: BorderRadius.circular(AppSizes.radiusLg),
//         side: BorderSide(
//           color: Theme.of(context).dividerColor.withValues(alpha: 0.12),
//         ),
//       ),
//       items: items
//           .map(
//             (item) => PopupMenuItem<T>(
//               value: item.value,
//               height: 52,
//               padding: const EdgeInsets.symmetric(horizontal: AppSizes.base),
//               child: Text(
//                 item.label,
//                 overflow: TextOverflow.ellipsis,
//                 style: style ??
//                     Theme.of(context).textTheme.bodyMedium?.copyWith(
//                           color: Theme.of(context).brightness == Brightness.dark
//                               ? Colors.white
//                               : AppColors.textDark,
//                           fontWeight: FontWeight.w500,
//                         ),
//               ),
//             ),
//           )
//           .toList(),
//     );

//     if (selected == null) return;
//     field.didChange(selected);
//     onChanged?.call(selected);
//   }

//   @override
//   Widget build(BuildContext context) {
//     final effectiveDecoration = decoration.copyWith(
//       errorText: field.errorText,
//       suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
//     );
//     String? selectedLabel;
//     for (final item in items) {
//       if (item.value == field.value) {
//         selectedLabel = item.label;
//         break;
//       }
//     }

//     return Builder(
//       builder: (fieldContext) => GestureDetector(
//         onTap: isEnabled ? () => _openMenu(fieldContext) : null,
//         child: InputDecorator(
//           decoration: effectiveDecoration,
//           isEmpty: selectedLabel == null,
//           isFocused: false,
//           child: Text(
//             selectedLabel ?? hintText ?? '',
//             overflow: TextOverflow.ellipsis,
//             style: style ??
//                 Theme.of(context).textTheme.bodyMedium?.copyWith(
//                       color: selectedLabel == null
//                           ? Theme.of(context).hintColor
//                           : Theme.of(context).brightness == Brightness.dark
//                               ? Colors.white
//                               : AppColors.textDark,
//                     ),
//           ),
//         ),
//       ),
//     );
//   }
// }


import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/constants/constants.dart';

class CustomPopupMenuItem<T> {
  const CustomPopupMenuItem({
    required this.value,
    required this.label,
  });

  final T value;
  final String label;
}

/// A form field that opens a popup menu anchored to the field.
///
/// - Menu is positioned relative to the navigator overlay, kept inside the
///   safe area, and flips above the field when there is no room below
///   (keyboard and system insets are taken into account).
/// - Supports validation, `autovalidateMode`, `onSaved`, disabled state,
///   keyboard focus and screen-reader semantics.
/// - The current selection is marked with a check in the menu.
class CustomPopupMenuFormField<T> extends FormField<T> {
  CustomPopupMenuFormField({
    super.key,
    required List<CustomPopupMenuItem<T>> items,
    T? initialValue,
    InputDecoration? decoration,
    TextStyle? style,
    ValueChanged<T?>? onChanged,
    FormFieldValidator<T>? validator,
    FormFieldSetter<T>? onSaved,
    AutovalidateMode? autovalidateMode,
    bool enabled = true,
    String? hintText,
  }) : super(
          initialValue: initialValue,
          validator: validator,
          onSaved: onSaved,
          autovalidateMode: autovalidateMode,
          enabled: enabled,
          builder: (field) => _CustomPopupMenuFieldBody<T>(
            field: field,
            items: items,
            decoration: decoration ?? const InputDecoration(),
            style: style,
            onChanged: onChanged,
            hintText: hintText,
            isEnabled: enabled,
          ),
        );
}

class _CustomPopupMenuFieldBody<T> extends StatefulWidget {
  const _CustomPopupMenuFieldBody({
    required this.field,
    required this.items,
    required this.decoration,
    required this.style,
    required this.onChanged,
    required this.hintText,
    required this.isEnabled,
  });

  final FormFieldState<T> field;
  final List<CustomPopupMenuItem<T>> items;
  final InputDecoration decoration;
  final TextStyle? style;
  final ValueChanged<T?>? onChanged;
  final String? hintText;
  final bool isEnabled;

  @override
  State<_CustomPopupMenuFieldBody<T>> createState() =>
      _CustomPopupMenuFieldBodyState<T>();
}

class _CustomPopupMenuFieldBodyState<T>
    extends State<_CustomPopupMenuFieldBody<T>> {
  static const double _itemHeight = 52;
  // PopupMenu adds this padding above and below the items.
  static const double _menuVerticalPadding = 8;
  static const double _minMenuWidth = 180;

  bool _isOpen = false;
  bool _hasFocus = false;

  String? get _selectedLabel {
    for (final item in widget.items) {
      if (item.value == widget.field.value) return item.label;
    }
    return null;
  }

  TextStyle? _valueStyle(ThemeData theme) {
    final base = widget.style ??
        theme.textTheme.bodyMedium?.copyWith(
          color: theme.brightness == Brightness.dark
              ? Colors.white
              : AppColors.textDark,
        );
    return widget.isEnabled ? base : base?.copyWith(color: theme.disabledColor);
  }

  Future<void> _openMenu() async {
    if (!widget.isEnabled || widget.items.isEmpty || _isOpen) return;

    final fieldBox = context.findRenderObject();
    final overlayBox =
        Navigator.of(context).overlay?.context.findRenderObject();
    if (fieldBox is! RenderBox ||
        !fieldBox.hasSize ||
        overlayBox is! RenderBox ||
        !overlayBox.hasSize) {
      return;
    }

    // Close the keyboard / any focused text field before opening the menu.
    FocusScope.of(context).unfocus();

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final safePadding = MediaQuery.paddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final currentValue = widget.field.value;

    // ---- Geometry (all relative to the navigator overlay) ----
    final overlaySize = overlayBox.size;
    final fieldRect =
        fieldBox.localToGlobal(Offset.zero, ancestor: overlayBox) &
            fieldBox.size;

    const double edge = AppSizes.base;
    const double gap = AppSizes.xs;

    final minTop = safePadding.top + edge;
    final maxBottom = overlaySize.height -
        math.max(safePadding.bottom, viewInsets.bottom) -
        edge;

    // Width: at least the field width (or 180), never wider than the screen.
    final maxWidth = math.max(0.0, overlaySize.width - edge * 2);
    final menuWidth = math.min(math.max(fieldRect.width, _minMenuWidth), maxWidth);
    final left = fieldRect.left
        .clamp(edge, math.max(edge, overlaySize.width - edge - menuWidth))
        .toDouble();

    // Height: fit the items, but not more than 55% of the screen.
    final contentHeight =
        widget.items.length * _itemHeight + _menuVerticalPadding * 2;
    final idealHeight = math.min(
      contentHeight,
      math.min(
        math.max(0.0, maxBottom - minTop),
        overlaySize.height * 0.55,
      ),
    );

    // Open below the field if it fits (or if there is more room below),
    // otherwise flip above it.
    final spaceBelow = maxBottom - fieldRect.bottom - gap;
    final spaceAbove = fieldRect.top - gap - minTop;
    final openBelow = idealHeight <= spaceBelow || spaceBelow >= spaceAbove;
    final space = openBelow ? spaceBelow : spaceAbove;
    final menuHeight = math.max(_itemHeight, math.min(idealHeight, space));

    final rawTop =
        openBelow ? fieldRect.bottom + gap : fieldRect.top - gap - menuHeight;
    final top = rawTop
        .clamp(minTop, math.max(minTop, maxBottom - menuHeight))
        .toDouble();

    final menuRect = Rect.fromLTWH(left, top, menuWidth, menuHeight);

    final itemStyle = widget.style ??
        theme.textTheme.bodyMedium?.copyWith(
          color: isDark ? Colors.white : AppColors.textDark,
          fontWeight: FontWeight.w500,
        );

    setState(() => _isOpen = true);

    T? selected;
    try {
      selected = await showMenu<T>(
        context: context,
        position: RelativeRect.fromRect(
          menuRect,
          Offset.zero & overlaySize,
        ),
        constraints: BoxConstraints(
          minWidth: menuWidth,
          maxWidth: menuWidth,
          maxHeight: menuHeight,
        ),
        elevation: 10,
        color: theme.cardColor,
        shadowColor: theme.shadowColor.withValues(alpha: 0.2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusLg),
          side: BorderSide(
            color: theme.dividerColor.withValues(alpha: 0.12),
          ),
        ),
        // NOTE: `initialValue` is intentionally not passed. It makes
        // showMenu shift the menu so the selected row overlays the field,
        // which would break the anchored positioning above.
        items: widget.items.map((item) {
          final isSelected = item.value == currentValue;
          return PopupMenuItem<T>(
            value: item.value,
            height: _itemHeight,
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.base),
            child: Semantics(
              selected: isSelected,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: itemStyle,
                    ),
                  ),
                  if (isSelected) ...[
                    const SizedBox(width: AppSizes.sm),
                    Icon(
                      Icons.check_rounded,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                  ],
                ],
              ),
            ),
          );
        }).toList(),
      );
    } finally {
      if (mounted) setState(() => _isOpen = false);
    }

    // The form may have been disposed while the menu was open.
    if (!mounted || selected == null) return;
    widget.field.didChange(selected);
    widget.onChanged?.call(selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedLabel = _selectedLabel;
    final valueStyle = _valueStyle(theme);

    final decoration = widget.decoration.copyWith(
      enabled: widget.isEnabled,
      errorText: widget.field.errorText,
      hintText: widget.decoration.hintText ?? widget.hintText,
      hintStyle: widget.decoration.hintStyle ??
          valueStyle?.copyWith(color: theme.hintColor),
      suffixIcon: widget.decoration.suffixIcon ??
          Icon(
            _isOpen
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
          ),
    );

    return Semantics(
      button: true,
      enabled: widget.isEnabled,
      child: InkWell(
        onTap: widget.isEnabled ? _openMenu : null,
        canRequestFocus: widget.isEnabled,
        onFocusChange: (focused) {
          if (mounted) setState(() => _hasFocus = focused);
        },
        // Keep the original look: no ripple, focus is shown by the field.
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        child: InputDecorator(
          decoration: decoration,
          isEmpty: selectedLabel == null,
          isFocused: _hasFocus || _isOpen,
          // Always provide a child so the field height doesn't jump between
          // the empty and selected states. The hint comes from `decoration`.
          child: Text(
            selectedLabel ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: valueStyle,
          ),
        ),
      ),
    );
  }
}