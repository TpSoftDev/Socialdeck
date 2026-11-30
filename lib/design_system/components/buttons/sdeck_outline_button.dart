/*------------------------ sdeck_outline_button.dart -------------------------*/
// Outline Button component for the SocialDeck design system
// Handles all variations: 2 shapes × 4 states × 4 icon locations × 3 sizes = 96 variants
//
// Usage:
//   SDeckOutlineButton(text: 'Click me')
//   SDeckOutlineButton(text: 'Save', icon: Icon(...), iconLocation: SDeckButtonIconLocation.left)
//   SDeckOutlineButton(icon: Icon(...), iconLocation: SDeckButtonIconLocation.only)
/*---------------------------------------------------------------------------*/

/*NE: I learned a how working with fonts, spacing, colors, and all the other formatting
looks in code when we take it from the Figma screens Ethan designed. Looks like it will
not too horrible (hopefully)!*/

//-------------------------------- Imports -----------------------------------//
import 'package:flutter/material.dart';
import '../../tokens/colors/index.dart';
import '../../tokens/spacing/index.dart';
import '../../tokens/typography/font_sizes.dart';
import '../../tokens/typography/line_heights.dart';
import '../../tokens/typography/font_weights.dart';
import '../../tokens/effects/box_shadows.dart';
import '../../tokens/icons/index.dart';
import 'button_enums.dart';

//============================ SDeckOutlineButton ============================//
// This StatefulWidget manages its own interaction states and rebuilds
// efficiently when users interact with it. A single parameterized constructor
// provides flexible configuration while maintaining consistent behavior.
class SDeckOutlineButton extends StatefulWidget {
  //------------------------------- Properties -----------------------------//

  /// Button text content - required unless iconLocation is only
  final String? text;

  /// Callback function when button is tapped - null disables the button
  final VoidCallback? onPressed;

  /// Size configuration - determines padding and text size
  final SDeckButtonSize size;

  /// Button shape - controls corner rounding
  final SDeckButtonShape shape;

  /// Icon location - determines icon placement and layout
  final SDeckButtonIconLocation iconLocation;

  /// Optional icon widget - must be provided if iconLocation is left/right/only
  final Widget? icon;

  /// Whether button responds to interactions - false grays it out
  final bool enabled;

  /// Whether button stretches full width - false hugs content
  final bool fullWidth;

  /// Gap between icon and text when both are present.
  final double iconTextGap;

  /// Figma Outline Button > Type. [brightCoral] is the Kick / destructive outline.
  final SDeckOutlineButtonColor color;

  //*************************** Constructor **********************************//
  const SDeckOutlineButton({
    super.key,
    this.text,
    this.icon,
    this.size = SDeckButtonSize.medium,
    this.iconLocation = SDeckButtonIconLocation.none,
    this.shape = SDeckButtonShape.default_,
    this.onPressed,
    this.enabled = true,
    this.fullWidth = false,
    this.iconTextGap = SDeckSpace.gap4,
    this.color = SDeckOutlineButtonColor.primary,
  }) : assert(
         (iconLocation == SDeckButtonIconLocation.only && icon != null) ||
             (iconLocation != SDeckButtonIconLocation.only && text != null),
         'Icon-only buttons require icon, others require text',
       );

  @override
  State<SDeckOutlineButton> createState() => _SDeckOutlineButtonState();
}

//========================= _SDeckOutlineButtonState ==========================//
// COMPONENT STATE MANAGEMENT
//
// This class handles the button's interactive behavior and visual feedback.
// It automatically manages state transitions and triggers rebuilds only when
// the visual appearance needs to change.

class _SDeckOutlineButtonState extends State<SDeckOutlineButton> {
  bool _hovered = false;
  bool _pressed = false;

  /// Disabled wins, then pressed, then hover, then enabled.
  SDeckButtonState get _currentState {
    if (!widget.enabled) return SDeckButtonState.disabled;
    if (_pressed) return SDeckButtonState.pressed;
    if (_hovered) return SDeckButtonState.hover;
    return SDeckButtonState.enabled;
  }

  //*************************** Build Method ******************************//
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: widget.enabled ? (_) => _setHovered(true) : null,
      onExit:
          widget.enabled
              ? (_) {
                _setHovered(false);
                _setPressed(false);
              }
              : null,
      child: GestureDetector(
        onTapDown: widget.enabled ? (_) => _setPressed(true) : null,
        onTapUp: widget.enabled ? (_) => _setPressed(false) : null,
        onTapCancel: widget.enabled ? () => _setPressed(false) : null,
        onTap: widget.enabled ? widget.onPressed : null,

        child: Container(
          // WIDTH BEHAVIOR
          width: widget.fullWidth ? double.infinity : null,

          // SPACING - Uses design tokens for consistency
          padding: _getPadding(),

          // APPEARANCE - Surface background with themed border
          decoration: BoxDecoration(
            color: _getBackgroundColor(context), // State-aware surface color
            border: Border.all(
              color: _getBorderColor(context), // State-aware border color
              width: SDeckSize.size4, // 4px - matches Figma size4 token
            ),
            borderRadius: BorderRadius.circular(_getBorderRadius()),
            // Shadow removed for disabled state per Figma specifications
            boxShadow: SDeckBoxShadows.noShadow(),
            // _currentState == SDeckButtonState.disabled
            //     ? null
            //     : SDeckBoxShadows.boxShadowLow(context.semantic.shadow),
          ),

          // CONTENT LAYOUT
          child: Row(
            mainAxisSize:
                widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: _buildButtonContent(context),
          ),
        ),
      ),
    );
  }

  //**************************** Helper Methods ******************************//
  void _setHovered(bool value) {
    if (!mounted || _hovered == value) return;
    setState(() => _hovered = value);
  }

  void _setPressed(bool value) {
    if (!mounted || _pressed == value) return;
    setState(() => _pressed = value);
  }

  /// Gets padding based on button size using design tokens
  EdgeInsets _getPadding() {
    switch (widget.size) {
      case SDeckButtonSize.small:
        return const EdgeInsets.symmetric(
          horizontal: SDeckSpace.padding16, // 16px - matches Figma
          vertical:
              SDeckSpace.padding12, // 12px (44px height - 20px line height) / 2
        );
      case SDeckButtonSize.medium:
        return const EdgeInsets.symmetric(
          horizontal: SDeckSpace.padding24, // 24px - matches Figma
          vertical:
              SDeckSpace.padding16, // 16px (54px height - 22px line height) / 2
        );
      case SDeckButtonSize.large:
        return const EdgeInsets.symmetric(
          horizontal: SDeckSpace.padding32, // 32px - matches Figma
          vertical:
              SDeckSpace.padding24, // 24px (72px height - 24px line height) / 2
        );
    }
  }

  /// Gets border radius based on size and shape using design tokens
  ///
  /// Radius values are carefully chosen to maintain visual consistency:
  /// • Default: 16px (Figma: Radius/Border Radius/borderRadius16)
  /// • Round: Scales with button size for proportional appearance
  ///
  /// @return double radius value in logical pixels
  double _getBorderRadius() {
    if (widget.shape == SDeckButtonShape.default_) {
      return SDeckRadius.borderRadius16;
    } else {
      // Scale round radius with button size
      switch (widget.size) {
        case SDeckButtonSize.small:
        case SDeckButtonSize.medium:
          return SDeckRadius.borderRadius24; // 24px - matches Figma
        case SDeckButtonSize.large:
          return SDeckRadius.borderRadius48; // 48px - matches Figma
      }
    }
  }

  /// Gets background color based on current state using theme-aware extensions
  ///
  /// THEME SYSTEM INTEGRATION:
  /// This method leverages the color extension system to automatically
  /// provide the correct colors for the current theme (light/dark).
  ///
  Color _getBackgroundColor(BuildContext context) {
    // Outline buttons use primarySurface for all states (matches Figma)
    return context.component.outlineButtonPrimarySurface;
  }

  /// Gets border color based on current state using theme-aware extensions
  Color _getBorderColor(BuildContext context) {
    if (widget.color == SDeckOutlineButtonColor.brightCoral) {
      final bool dark = Theme.of(context).brightness == Brightness.dark;
      switch (_currentState) {
        case SDeckButtonState.enabled:
          // Light #D11001 at 20%. Semantic Dark #FFA69E at 20%.
          final Color border =
              dark
                  ? SDeckBaseColors.brightCoral[300]!
                  : SDeckBaseColors.brightCoral[700]!;
          return border.withValues(alpha: 0.2);
        case SDeckButtonState.hover:
        case SDeckButtonState.pressed:
          // #FE6F61 in both modes.
          return SDeckBaseColors.brightCoral[500]!;
        case SDeckButtonState.disabled:
          return context.component.outlineButtonBorderDisabled;
      }
    }
    switch (_currentState) {
      case SDeckButtonState.enabled:
        return context.component.outlineButtonBorder;
      case SDeckButtonState.hover:
        return context.component.outlineButtonBorderHover;
      case SDeckButtonState.pressed:
        return context.component.outlineButtonBorderPressed;
      case SDeckButtonState.disabled:
        return context.component.outlineButtonBorderDisabled;
    }
  }

  /// Gets text color based on current state using theme-aware extensions
  Color _getTextColor(BuildContext context) {
    if (widget.color == SDeckOutlineButtonColor.brightCoral &&
        _currentState != SDeckButtonState.disabled) {
      // #FE6F61 in both modes, including hover and pressed.
      return SDeckBaseColors.brightCoral[500]!;
    }
    switch (_currentState) {
      case SDeckButtonState.enabled:
      case SDeckButtonState.hover:
      case SDeckButtonState.pressed:
        return context.component.outlineButtonText;
      case SDeckButtonState.disabled:
        return context.component.outlineButtonTextDisabled;
    }
  }

  /// Gets icon color based on current state using theme-aware extensions
  ///
  /// Outline buttons only change icon color for disabled state.
  /// Enabled and pressed states all use the same icon color.
  Color _getIconColor(BuildContext context) {
    if (widget.color == SDeckOutlineButtonColor.brightCoral &&
        _currentState != SDeckButtonState.disabled) {
      return SDeckBaseColors.brightCoral[500]!;
    }
    switch (_currentState) {
      case SDeckButtonState.enabled:
      case SDeckButtonState.hover:
      case SDeckButtonState.pressed:
        return context.component.outlineButtonIcon;
      case SDeckButtonState.disabled:
        return context.component.outlineButtonIconDisabled;
    }
  }

  /// Wraps icon with state-aware color if it's a monochrome SDeckIcon
  ///
  /// SMART DETECTION:
  /// • If icon is SDeckIcons with color != null → assume monochrome → wrap with state color
  /// • If icon is SDeckIcons with color == null → assume multi-colored → use as-is
  /// • If icon is not SDeckIcons → use as-is (safe fallback)
  ///
  /// This ensures monochrome icons match text colors while preserving multi-colored icons.
  Widget _wrapIconWithColor(BuildContext context, Widget icon) {
    // Check if icon is SDeckIcons instance
    if (icon is SDeckIcons) {
      // If icon has a color set, assume it's monochrome and wrap with state-aware color
      if (icon.color != null) {
        return ColorFiltered(
          colorFilter: ColorFilter.mode(
            _getIconColor(context),
            BlendMode.srcIn,
          ),
          child: icon,
        );
      }
      // If color is null, assume multi-colored (like Google logo) - use as-is
    }
    // Not an SDeckIcons or doesn't need wrapping - return as-is
    return icon;
  }

  /// Gets text style based on button size using theme-aware text colors
  TextStyle _getTextStyle(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = _getTextColor(context); // State-aware text color

    switch (widget.size) {
      case SDeckButtonSize.small:
        // Compact text for small buttons - matches Figma Body Small
        return theme.textTheme.labelLarge!.copyWith(
          fontSize: SDeckFontSizes.bodySmall, // 16px
          fontWeight: SDeckFontWeights.medium, // 500 - matches Figma
          height:
              SDeckLineHeights.bodySmall /
              SDeckFontSizes.bodySmall, // 20px / 16px = 1.25
          color: textColor,
        );
      case SDeckButtonSize.medium:
        // Standard text size for most buttons - matches Figma Body Medium
        return theme.textTheme.labelLarge!.copyWith(
          fontSize: SDeckFontSizes.bodyMedium, // 18px
          fontWeight: SDeckFontWeights.medium, // 500 - matches Figma
          height:
              SDeckLineHeights.bodyMedium /
              SDeckFontSizes.bodyMedium, // 22px / 18px = 1.222...
          color: textColor,
        );
      case SDeckButtonSize.large:
        // Prominent text for large buttons - matches Figma Body Large
        return theme.textTheme.titleMedium!.copyWith(
          fontSize: SDeckFontSizes.bodyLarge, // 20px
          fontWeight: SDeckFontWeights.medium, // 500 - matches Figma
          height:
              SDeckLineHeights.bodyLarge /
              SDeckFontSizes.bodyLarge, // 24px / 20px = 1.2
          color: textColor,
        );
    }
  }

  /// Builds the button content (text and optional icon) with proper spacing
  ///
  /// LAYOUT LOGIC:
  /// This method constructs the button's content based on icon location:
  /// • none: Just centered text
  /// • left: Icon + gap + text (left-aligned)
  /// • right: Text + gap + icon (right-aligned but content centered)
  /// • only: Icon only, no text (square/circular button)
  ///
  List<Widget> _buildButtonContent(BuildContext context) {
    final List<Widget> children = [];

    // Handle icon-only case
    if (widget.iconLocation == SDeckButtonIconLocation.only) {
      return widget.icon != null
          ? [_wrapIconWithColor(context, widget.icon!)]
          : [];
    }

    // Add left icon if configured
    if (widget.iconLocation == SDeckButtonIconLocation.left &&
        widget.icon != null) {
      children.add(_wrapIconWithColor(context, widget.icon!));
      children.add(SizedBox(width: widget.iconTextGap));
    }

    // Add text (always present for non-icon-only buttons)
    if (widget.text != null) {
      children.add(
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.text!,
              maxLines: 1,
              softWrap: false,
              style: _getTextStyle(context),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    // Add right icon if configured
    if (widget.iconLocation == SDeckButtonIconLocation.right &&
        widget.icon != null) {
      children.add(SizedBox(width: widget.iconTextGap));
      children.add(_wrapIconWithColor(context, widget.icon!));
    }

    return children;
  }
}
