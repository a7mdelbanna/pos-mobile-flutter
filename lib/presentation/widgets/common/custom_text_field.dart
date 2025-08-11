import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:responsive_framework/responsive_framework.dart';

import '../../../config/app_theme.dart';

/// Custom animated text field with validation and responsive design
class CustomTextField extends StatefulWidget {
  const CustomTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.labelText,
    this.hintText,
    this.helperText,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.enabled = true,
    this.readOnly = false,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autocorrect = true,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.inputFormatters,
    this.animationDelay,
    this.showAnimations = true,
    this.errorText,
    this.isDense,
    this.contentPadding,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? labelText;
  final String? hintText;
  final String? helperText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final bool enabled;
  final bool readOnly;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final bool autocorrect;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final VoidCallback? onTap;
  final List<TextInputFormatter>? inputFormatters;
  final Duration? animationDelay;
  final bool showAnimations;
  final String? errorText;
  final bool? isDense;
  final EdgeInsetsGeometry? contentPadding;

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField>
    with SingleTickerProviderStateMixin {
  
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  
  late FocusNode _focusNode;
  String? _currentError;
  bool _hasBeenFocused = false;
  
  @override
  void initState() {
    super.initState();
    
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocusChange);
    
    _initializeAnimations();
    
    if (widget.showAnimations) {
      Future.delayed(
        widget.animationDelay ?? Duration.zero,
        () => _controller.forward(),
      );
    } else {
      _controller.value = 1.0;
    }
  }
  
  void _initializeAnimations() {
    _controller = AnimationController(
      duration: AppAnimations.standard,
      vsync: this,
    );
    
    _scaleAnimation = Tween<double>(
      begin: 0.95,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: AppAnimations.emphasized,
    ));
    
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: AppAnimations.easeOut,
    ));
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: AppAnimations.emphasized,
    ));
  }
  
  void _onFocusChange() {
    if (_focusNode.hasFocus && !_hasBeenFocused) {
      _hasBeenFocused = true;
      HapticFeedback.selectionClick();
    }
    
    if (!_focusNode.hasFocus && _hasBeenFocused) {
      _validateField();
    }
  }
  
  void _validateField() {
    if (widget.validator != null) {
      final error = widget.validator!(widget.controller.text);
      if (error != _currentError) {
        setState(() {
          _currentError = error;
        });
        
        if (error != null) {
          _triggerErrorAnimation();
        }
      }
    }
  }
  
  void _triggerErrorAnimation() {
    HapticFeedback.lightImpact();
    _controller
      ..reset()
      ..forward();
  }
  
  @override
  void didUpdateWidget(CustomTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    if (widget.errorText != oldWidget.errorText) {
      setState(() {
        _currentError = widget.errorText;
      });
      
      if (widget.errorText != null) {
        _triggerErrorAnimation();
      }
    }
  }
  
  @override
  void dispose() {
    if (widget.focusNode == null) {
      _focusNode.dispose();
    }
    _controller.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveBreakpoints.of(context);
    final theme = Theme.of(context);
    
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return SlideTransition(
          position: _slideAnimation,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Transform.scale(
              scale: _scaleAnimation.value,
              child: _buildTextField(responsive, theme),
            ),
          ),
        );
      },
    );
  }
  
  Widget _buildTextField(ResponsiveBreakpoints responsive, ThemeData theme) {
    final hasError = _currentError != null;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Main text field
        TextField(
          controller: widget.controller,
          focusNode: _focusNode,
          decoration: _buildInputDecoration(theme, hasError),
          obscureText: widget.obscureText,
          enabled: widget.enabled,
          readOnly: widget.readOnly,
          maxLines: widget.maxLines,
          minLines: widget.minLines,
          maxLength: widget.maxLength,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          textCapitalization: widget.textCapitalization,
          autocorrect: widget.autocorrect,
          inputFormatters: widget.inputFormatters,
          style: _getTextStyle(responsive, theme),
          onChanged: (value) {
            widget.onChanged?.call(value);
            if (_hasBeenFocused && widget.validator != null) {
              Future.delayed(const Duration(milliseconds: 300), () {
                _validateField();
              });
            }
          },
          onSubmitted: widget.onSubmitted,
          onTap: widget.onTap,
        ),
        
        // Error text with animation
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.xs,
              left: AppSpacing.sm,
              right: AppSpacing.sm,
            ),
            child: Text(
              _currentError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            )
                .animate()
                .fadeIn(duration: 200.ms)
                .moveY(begin: -10, duration: 200.ms),
          ),
      ],
    );
  }
  
  InputDecoration _buildInputDecoration(ThemeData theme, bool hasError) {
    final responsive = ResponsiveBreakpoints.of(context);
    
    return InputDecoration(
      labelText: widget.labelText,
      hintText: widget.hintText,
      helperText: hasError ? null : widget.helperText,
      prefixIcon: widget.prefixIcon,
      suffixIcon: widget.suffixIcon,
      isDense: widget.isDense,
      contentPadding: widget.contentPadding ?? EdgeInsets.all(
        responsive.isMobile ? AppSpacing.md : AppSpacing.lg,
      ),
      
      // Error styling
      errorText: null, // We handle error display separately
      
      // Custom border styling
      border: _buildBorder(theme.colorScheme.outline),
      enabledBorder: _buildBorder(theme.colorScheme.outline),
      focusedBorder: _buildBorder(
        hasError ? theme.colorScheme.error : theme.colorScheme.primary,
        width: 2,
      ),
      errorBorder: _buildBorder(theme.colorScheme.error, width: 2),
      focusedErrorBorder: _buildBorder(theme.colorScheme.error, width: 2),
      
      // Fill color with focus animation
      filled: true,
      fillColor: _focusNode.hasFocus
          ? theme.colorScheme.surfaceVariant.withOpacity(0.8)
          : theme.colorScheme.surfaceVariant.withOpacity(0.4),
      
      // Text styles
      labelStyle: theme.textTheme.bodyMedium?.copyWith(
        color: hasError
            ? theme.colorScheme.error
            : _focusNode.hasFocus
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant,
      ),
      
      hintStyle: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant.withOpacity(0.6),
      ),
      
      helperStyle: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
      
      // Icon colors
      prefixIconColor: WidgetStateColor.resolveWith((states) {
        if (hasError) return theme.colorScheme.error;
        if (states.contains(WidgetState.focused)) return theme.colorScheme.primary;
        return theme.colorScheme.onSurfaceVariant;
      }),
      
      suffixIconColor: WidgetStateColor.resolveWith((states) {
        if (hasError) return theme.colorScheme.error;
        if (states.contains(WidgetState.focused)) return theme.colorScheme.primary;
        return theme.colorScheme.onSurfaceVariant;
      }),
    );
  }
  
  OutlineInputBorder _buildBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: color,
        width: width,
      ),
    );
  }
  
  TextStyle? _getTextStyle(ResponsiveBreakpoints responsive, ThemeData theme) {
    final baseStyle = theme.textTheme.bodyLarge;
    
    if (responsive.isMobile) {
      return baseStyle?.copyWith(fontSize: 16); // Prevent zoom on iOS
    }
    
    return baseStyle;
  }
}

/// Specialized text fields for common use cases
class PasswordTextField extends StatefulWidget {
  const PasswordTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.labelText = 'Password',
    this.hintText,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.animationDelay,
    this.showAnimations = true,
    this.showPasswordToggle = true,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String labelText;
  final String? hintText;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final Duration? animationDelay;
  final bool showAnimations;
  final bool showPasswordToggle;

  @override
  State<PasswordTextField> createState() => _PasswordTextFieldState();
}

class _PasswordTextFieldState extends State<PasswordTextField> {
  bool _obscureText = true;
  
  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      labelText: widget.labelText,
      hintText: widget.hintText,
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: widget.showPasswordToggle
          ? IconButton(
              icon: Icon(
                _obscureText ? Icons.visibility : Icons.visibility_off,
              ),
              onPressed: () {
                setState(() {
                  _obscureText = !_obscureText;
                });
                HapticFeedback.selectionClick();
              },
            )
          : null,
      obscureText: _obscureText,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      animationDelay: widget.animationDelay,
      showAnimations: widget.showAnimations,
    );
  }
}

class EmailTextField extends StatelessWidget {
  const EmailTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.labelText = 'Email',
    this.hintText,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.animationDelay,
    this.showAnimations = true,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String labelText;
  final String? hintText;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final Duration? animationDelay;
  final bool showAnimations;

  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      controller: controller,
      focusNode: focusNode,
      labelText: labelText,
      hintText: hintText,
      prefixIcon: const Icon(Icons.email_outlined),
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      validator: validator,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      animationDelay: animationDelay,
      showAnimations: showAnimations,
    );
  }
}

class SearchTextField extends StatelessWidget {
  const SearchTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.hintText = 'Search...',
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.animationDelay,
    this.showAnimations = true,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hintText;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final VoidCallback? onClear;
  final Duration? animationDelay;
  final bool showAnimations;

  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      controller: controller,
      focusNode: focusNode,
      hintText: hintText,
      prefixIcon: const Icon(Icons.search),
      suffixIcon: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, child) {
          if (value.text.isEmpty) return const SizedBox.shrink();
          
          return IconButton(
            icon: const Icon(Icons.clear),
            onPressed: () {
              controller.clear();
              onClear?.call();
              HapticFeedback.selectionClick();
            },
          );
        },
      ),
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      animationDelay: animationDelay,
      showAnimations: showAnimations,
    );
  }
}