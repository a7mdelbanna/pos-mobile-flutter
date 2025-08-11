import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:responsive_framework/responsive_framework.dart';

import '../../../config/app_theme.dart';

/// Animated button with various styles and effects
class AnimatedButton extends StatefulWidget {
  const AnimatedButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.style = AnimatedButtonStyle.filled,
    this.size = AnimatedButtonSize.medium,
    this.isLoading = false,
    this.isEnabled = true,
    this.animateOnTap = true,
    this.animateOnHover = true,
    this.customColor,
    this.customTextColor,
    this.borderRadius,
    this.elevation,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.animationDuration,
    this.hapticFeedback = true,
    this.icon,
    this.iconPosition = IconPosition.left,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final AnimatedButtonStyle style;
  final AnimatedButtonSize size;
  final bool isLoading;
  final bool isEnabled;
  final bool animateOnTap;
  final bool animateOnHover;
  final Color? customColor;
  final Color? customTextColor;
  final BorderRadius? borderRadius;
  final double? elevation;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final Duration? animationDuration;
  final bool hapticFeedback;
  final IconData? icon;
  final IconPosition iconPosition;

  @override
  State<AnimatedButton> createState() => _AnimatedButtonState();
}

class _AnimatedButtonState extends State<AnimatedButton>
    with TickerProviderStateMixin {
  
  late AnimationController _scaleController;
  late AnimationController _rippleController;
  late AnimationController _loadingController;
  
  late Animation<double> _scaleAnimation;
  late Animation<double> _rippleAnimation;
  late Animation<double> _rotationAnimation;
  
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
  }

  void _initializeAnimations() {
    _scaleController = AnimationController(
      duration: widget.animationDuration ?? AppAnimations.fast,
      vsync: this,
    );

    _rippleController = AnimationController(
      duration: AppAnimations.standard,
      vsync: this,
    );

    _loadingController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 0.95,
    ).animate(CurvedAnimation(
      parent: _scaleController,
      curve: AppAnimations.easeInOut,
    ));

    _rippleAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _rippleController,
      curve: AppAnimations.easeOut,
    ));

    _rotationAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _loadingController,
      curve: Curves.linear,
    ));

    if (widget.isLoading) {
      _loadingController.repeat();
    }
  }

  @override
  void didUpdateWidget(AnimatedButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    if (widget.isLoading != oldWidget.isLoading) {
      if (widget.isLoading) {
        _loadingController.repeat();
      } else {
        _loadingController.stop();
        _loadingController.reset();
      }
    }
  }

  void _onTapDown(TapDownDetails details) {
    if (!widget.animateOnTap || !widget.isEnabled || widget.isLoading) return;
    
    setState(() {
      _isPressed = true;
    });
    
    _scaleController.forward();
    _rippleController.forward();
  }

  void _onTapUp(TapUpDetails details) {
    if (!widget.animateOnTap) return;
    
    setState(() {
      _isPressed = false;
    });
    
    _scaleController.reverse();
    
    if (widget.hapticFeedback) {
      HapticFeedback.lightImpact();
    }
  }

  void _onTapCancel() {
    if (!widget.animateOnTap) return;
    
    setState(() {
      _isPressed = false;
    });
    
    _scaleController.reverse();
  }

  void _onTap() {
    if (!widget.isEnabled || widget.isLoading) return;
    
    if (widget.hapticFeedback) {
      HapticFeedback.lightImpact();
    }
    
    widget.onPressed?.call();
  }

  void _onHover(bool hovering) {
    if (!widget.animateOnHover) return;
    
    setState(() {
      _isHovered = hovering;
    });
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _rippleController.dispose();
    _loadingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveBreakpoints.of(context);
    final theme = Theme.of(context);
    
    return Container(
      margin: widget.margin,
      child: AnimatedBuilder(
        animation: Listenable.merge([_scaleController, _rippleController]),
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnimation.value,
            child: _buildButton(responsive, theme),
          );
        },
      ),
    );
  }

  Widget _buildButton(ResponsiveBreakpoints responsive, ThemeData theme) {
    final buttonConfig = _getButtonConfig(responsive, theme);
    
    Widget button;
    
    switch (widget.style) {
      case AnimatedButtonStyle.filled:
        button = _buildFilledButton(buttonConfig, theme);
        break;
      case AnimatedButtonStyle.outlined:
        button = _buildOutlinedButton(buttonConfig, theme);
        break;
      case AnimatedButtonStyle.text:
        button = _buildTextButton(buttonConfig, theme);
        break;
      case AnimatedButtonStyle.elevated:
        button = _buildElevatedButton(buttonConfig, theme);
        break;
      case AnimatedButtonStyle.icon:
        button = _buildIconButton(buttonConfig, theme);
        break;
      case AnimatedButtonStyle.fab:
        button = _buildFabButton(buttonConfig, theme);
        break;
    }

    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onTap: _onTap,
      child: MouseRegion(
        onEnter: (_) => _onHover(true),
        onExit: (_) => _onHover(false),
        child: AnimatedContainer(
          duration: AppAnimations.fast,
          transform: Matrix4.identity()..scale(_isHovered ? 1.02 : 1.0),
          child: button,
        ),
      ),
    );
  }

  Widget _buildFilledButton(_ButtonConfig config, ThemeData theme) {
    return Container(
      width: widget.width,
      height: widget.height ?? config.height,
      decoration: BoxDecoration(
        color: widget.isEnabled
            ? (widget.customColor ?? theme.colorScheme.primary)
            : theme.colorScheme.onSurface.withOpacity(0.12),
        borderRadius: widget.borderRadius ?? BorderRadius.circular(config.borderRadius),
        boxShadow: widget.elevation != null
            ? [
                BoxShadow(
                  color: theme.colorScheme.shadow.withOpacity(0.2),
                  blurRadius: widget.elevation!,
                  offset: Offset(0, widget.elevation! / 2),
                ),
              ]
            : null,
      ),
      child: _buildButtonContent(config, theme),
    );
  }

  Widget _buildOutlinedButton(_ButtonConfig config, ThemeData theme) {
    return Container(
      width: widget.width,
      height: widget.height ?? config.height,
      decoration: BoxDecoration(
        color: _isHovered && widget.isEnabled
            ? (widget.customColor ?? theme.colorScheme.primary).withOpacity(0.08)
            : Colors.transparent,
        border: Border.all(
          color: widget.isEnabled
              ? (widget.customColor ?? theme.colorScheme.outline)
              : theme.colorScheme.onSurface.withOpacity(0.12),
          width: 1,
        ),
        borderRadius: widget.borderRadius ?? BorderRadius.circular(config.borderRadius),
      ),
      child: _buildButtonContent(config, theme),
    );
  }

  Widget _buildTextButton(_ButtonConfig config, ThemeData theme) {
    return Container(
      width: widget.width,
      height: widget.height ?? config.height,
      decoration: BoxDecoration(
        color: _isHovered && widget.isEnabled
            ? (widget.customColor ?? theme.colorScheme.primary).withOpacity(0.08)
            : Colors.transparent,
        borderRadius: widget.borderRadius ?? BorderRadius.circular(config.borderRadius),
      ),
      child: _buildButtonContent(config, theme),
    );
  }

  Widget _buildElevatedButton(_ButtonConfig config, ThemeData theme) {
    return AnimatedContainer(
      duration: AppAnimations.fast,
      width: widget.width,
      height: widget.height ?? config.height,
      decoration: BoxDecoration(
        color: widget.isEnabled
            ? (widget.customColor ?? theme.colorScheme.surface)
            : theme.colorScheme.onSurface.withOpacity(0.12),
        borderRadius: widget.borderRadius ?? BorderRadius.circular(config.borderRadius),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withOpacity(0.15),
            blurRadius: _isHovered ? 8 : 4,
            offset: Offset(0, _isHovered ? 4 : 2),
          ),
        ],
      ),
      child: _buildButtonContent(config, theme),
    );
  }

  Widget _buildIconButton(_ButtonConfig config, ThemeData theme) {
    return Container(
      width: config.height,
      height: config.height,
      decoration: BoxDecoration(
        color: _isHovered && widget.isEnabled
            ? (widget.customColor ?? theme.colorScheme.primary).withOpacity(0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(config.height / 2),
      ),
      child: Center(
        child: _buildLoadingContent(
          Icon(
            widget.icon ?? Icons.add,
            color: widget.isEnabled
                ? (widget.customTextColor ?? theme.colorScheme.onSurface)
                : theme.colorScheme.onSurface.withOpacity(0.38),
            size: config.iconSize,
          ),
          theme,
        ),
      ),
    );
  }

  Widget _buildFabButton(_ButtonConfig config, ThemeData theme) {
    return Container(
      width: config.height,
      height: config.height,
      decoration: BoxDecoration(
        color: widget.isEnabled
            ? (widget.customColor ?? theme.colorScheme.primary)
            : theme.colorScheme.onSurface.withOpacity(0.12),
        borderRadius: BorderRadius.circular(config.height / 2),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withOpacity(0.25),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: _buildLoadingContent(
          Icon(
            widget.icon ?? Icons.add,
            color: widget.isEnabled
                ? (widget.customTextColor ?? theme.colorScheme.onPrimary)
                : theme.colorScheme.onSurface.withOpacity(0.38),
            size: config.iconSize,
          ),
          theme,
        ),
      ),
    );
  }

  Widget _buildButtonContent(_ButtonConfig config, ThemeData theme) {
    return Container(
      padding: widget.padding ?? EdgeInsets.symmetric(
        horizontal: config.horizontalPadding,
        vertical: config.verticalPadding,
      ),
      child: Center(
        child: _buildLoadingContent(
          _buildContentWithIcon(config, theme),
          theme,
        ),
      ),
    );
  }

  Widget _buildContentWithIcon(_ButtonConfig config, ThemeData theme) {
    if (widget.icon == null) {
      return DefaultTextStyle(
        style: config.textStyle.copyWith(
          color: _getTextColor(theme),
        ),
        child: widget.child,
      );
    }

    final icon = Icon(
      widget.icon,
      color: _getTextColor(theme),
      size: config.iconSize,
    );

    final text = DefaultTextStyle(
      style: config.textStyle.copyWith(
        color: _getTextColor(theme),
      ),
      child: widget.child,
    );

    if (widget.iconPosition == IconPosition.left) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          SizedBox(width: config.iconSpacing),
          text,
        ],
      );
    } else {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          text,
          SizedBox(width: config.iconSpacing),
          icon,
        ],
      );
    }
  }

  Widget _buildLoadingContent(Widget child, ThemeData theme) {
    if (!widget.isLoading) return child;

    return AnimatedBuilder(
      animation: _rotationAnimation,
      builder: (context, _) {
        return Transform.rotate(
          angle: _rotationAnimation.value * 2 * 3.14159,
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                _getTextColor(theme),
              ),
            ),
          ),
        );
      },
    );
  }

  Color _getTextColor(ThemeData theme) {
    if (!widget.isEnabled) {
      return theme.colorScheme.onSurface.withOpacity(0.38);
    }

    if (widget.customTextColor != null) {
      return widget.customTextColor!;
    }

    switch (widget.style) {
      case AnimatedButtonStyle.filled:
        return theme.colorScheme.onPrimary;
      case AnimatedButtonStyle.outlined:
      case AnimatedButtonStyle.text:
        return theme.colorScheme.primary;
      case AnimatedButtonStyle.elevated:
        return theme.colorScheme.onSurface;
      case AnimatedButtonStyle.icon:
        return theme.colorScheme.onSurface;
      case AnimatedButtonStyle.fab:
        return theme.colorScheme.onPrimary;
    }
  }

  _ButtonConfig _getButtonConfig(ResponsiveBreakpoints responsive, ThemeData theme) {
    switch (widget.size) {
      case AnimatedButtonSize.small:
        return _ButtonConfig(
          height: 32,
          horizontalPadding: AppSpacing.sm,
          verticalPadding: AppSpacing.xs,
          borderRadius: 8,
          textStyle: theme.textTheme.labelSmall!,
          iconSize: 16,
          iconSpacing: AppSpacing.xs,
        );
      case AnimatedButtonSize.medium:
        return _ButtonConfig(
          height: responsive.isMobile ? 48 : 40,
          horizontalPadding: AppSpacing.md,
          verticalPadding: AppSpacing.sm,
          borderRadius: 12,
          textStyle: theme.textTheme.labelMedium!,
          iconSize: 18,
          iconSpacing: AppSpacing.sm,
        );
      case AnimatedButtonSize.large:
        return _ButtonConfig(
          height: responsive.isMobile ? 56 : 48,
          horizontalPadding: AppSpacing.lg,
          verticalPadding: AppSpacing.md,
          borderRadius: 16,
          textStyle: theme.textTheme.labelLarge!,
          iconSize: 20,
          iconSpacing: AppSpacing.sm,
        );
    }
  }
}

class _ButtonConfig {
  const _ButtonConfig({
    required this.height,
    required this.horizontalPadding,
    required this.verticalPadding,
    required this.borderRadius,
    required this.textStyle,
    required this.iconSize,
    required this.iconSpacing,
  });

  final double height;
  final double horizontalPadding;
  final double verticalPadding;
  final double borderRadius;
  final TextStyle textStyle;
  final double iconSize;
  final double iconSpacing;
}

enum AnimatedButtonStyle {
  filled,
  outlined,
  text,
  elevated,
  icon,
  fab,
}

enum AnimatedButtonSize {
  small,
  medium,
  large,
}

enum IconPosition {
  left,
  right,
}