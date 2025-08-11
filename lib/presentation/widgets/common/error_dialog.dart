import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:responsive_framework/responsive_framework.dart';

import '../../../config/app_theme.dart';
import 'animated_button.dart';

/// Animated error dialog with various styles and actions
class ErrorDialog extends StatefulWidget {
  const ErrorDialog({
    super.key,
    required this.title,
    required this.message,
    this.type = ErrorType.error,
    this.primaryAction,
    this.secondaryAction,
    this.details,
    this.showDetails = false,
    this.canDismiss = true,
    this.icon,
  });

  final String title;
  final String message;
  final ErrorType type;
  final DialogAction? primaryAction;
  final DialogAction? secondaryAction;
  final String? details;
  final bool showDetails;
  final bool canDismiss;
  final IconData? icon;

  @override
  State<ErrorDialog> createState() => _ErrorDialogState();

  /// Show error dialog
  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    required String message,
    ErrorType type = ErrorType.error,
    DialogAction? primaryAction,
    DialogAction? secondaryAction,
    String? details,
    bool showDetails = false,
    bool canDismiss = true,
    IconData? icon,
    bool barrierDismissible = true,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible && canDismiss,
      builder: (context) => ErrorDialog(
        title: title,
        message: message,
        type: type,
        primaryAction: primaryAction,
        secondaryAction: secondaryAction,
        details: details,
        showDetails: showDetails,
        canDismiss: canDismiss,
        icon: icon,
      ),
    );
  }
}

class _ErrorDialogState extends State<ErrorDialog>
    with TickerProviderStateMixin {
  
  late AnimationController _scaleController;
  late AnimationController _shakeController;
  
  late Animation<double> _scaleAnimation;
  late Animation<double> _shakeAnimation;
  
  bool _showDetails = false;

  @override
  void initState() {
    super.initState();
    _showDetails = widget.showDetails;
    _initializeAnimations();
    _triggerHapticFeedback();
  }

  void _initializeAnimations() {
    _scaleController = AnimationController(
      duration: AppAnimations.standard,
      vsync: this,
    );

    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _scaleController,
      curve: AppAnimations.elastic,
    ));

    _shakeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _shakeController,
      curve: Curves.elasticIn,
    ));

    _scaleController.forward();

    if (widget.type == ErrorType.error || widget.type == ErrorType.critical) {
      Future.delayed(const Duration(milliseconds: 300), () {
        _shakeController.forward();
      });
    }
  }

  void _triggerHapticFeedback() {
    switch (widget.type) {
      case ErrorType.info:
        HapticFeedback.lightImpact();
        break;
      case ErrorType.warning:
        HapticFeedback.mediumImpact();
        break;
      case ErrorType.error:
      case ErrorType.critical:
        HapticFeedback.heavyImpact();
        break;
      case ErrorType.success:
        HapticFeedback.lightImpact();
        break;
    }
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveBreakpoints.of(context);
    final theme = Theme.of(context);

    return AnimatedBuilder(
      animation: Listenable.merge([_scaleController, _shakeController]),
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Transform.translate(
            offset: Offset(
              _shakeAnimation.value * 10 * 
              (0.5 - _shakeAnimation.value).abs() * 
              2,
              0,
            ),
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              child: _buildDialogContent(responsive, theme),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDialogContent(ResponsiveBreakpoints responsive, ThemeData theme) {
    return Container(
      constraints: BoxConstraints(
        maxWidth: responsive.isMobile ? 320 : 400,
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      margin: EdgeInsets.all(
        AppSpacing.getResponsiveSpacing(context, AppSpacing.md),
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withOpacity(0.25),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header with icon and close button
          _buildHeader(theme),
          
          // Content
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(
                AppSpacing.getResponsiveSpacing(context, AppSpacing.lg),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    widget.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: _getTypeColor(theme),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  
                  SizedBox(height: AppSpacing.md),
                  
                  // Message
                  Text(
                    widget.message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                      height: 1.5,
                    ),
                  ),
                  
                  // Details section
                  if (widget.details != null) _buildDetailsSection(theme),
                ],
              ),
            ),
          ),
          
          // Actions
          _buildActions(theme),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 300.ms, curve: Curves.easeOut)
        .moveY(begin: 30, duration: 300.ms, curve: Curves.easeOut);
  }

  Widget _buildHeader(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: _getTypeColor(theme).withOpacity(0.1),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Row(
        children: [
          // Icon
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _getTypeColor(theme).withOpacity(0.2),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(
              widget.icon ?? _getTypeIcon(),
              color: _getTypeColor(theme),
              size: 24,
            ),
          ),
          
          const Spacer(),
          
          // Close button
          if (widget.canDismiss)
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: Icon(
                Icons.close,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDetailsSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: AppSpacing.lg),
        
        // Toggle details button
        GestureDetector(
          onTap: () {
            setState(() {
              _showDetails = !_showDetails;
            });
            HapticFeedback.selectionClick();
          },
          child: Row(
            children: [
              Text(
                'Details',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Icon(
                _showDetails ? Icons.expand_less : Icons.expand_more,
                color: theme.colorScheme.primary,
              ),
            ],
          ),
        ),
        
        // Details content
        AnimatedContainer(
          duration: AppAnimations.standard,
          height: _showDetails ? null : 0,
          child: AnimatedOpacity(
            duration: AppAnimations.standard,
            opacity: _showDetails ? 1.0 : 0.0,
            child: _showDetails
                ? Container(
                    margin: const EdgeInsets.only(top: AppSpacing.sm),
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceVariant.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        widget.details!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  Widget _buildActions(ThemeData theme) {
    if (widget.primaryAction == null && widget.secondaryAction == null) {
      return _buildDefaultActions(theme);
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (widget.secondaryAction != null) ...[
            AnimatedButton(
              onPressed: () {
                widget.secondaryAction!.onPressed?.call();
                if (widget.secondaryAction!.dismissOnTap) {
                  Navigator.of(context).pop();
                }
              },
              style: AnimatedButtonStyle.text,
              size: AnimatedButtonSize.medium,
              child: Text(widget.secondaryAction!.label),
            ),
            SizedBox(width: AppSpacing.sm),
          ],
          
          if (widget.primaryAction != null)
            AnimatedButton(
              onPressed: () {
                widget.primaryAction!.onPressed?.call();
                if (widget.primaryAction!.dismissOnTap) {
                  Navigator.of(context).pop();
                }
              },
              style: widget.primaryAction!.style ?? AnimatedButtonStyle.filled,
              size: AnimatedButtonSize.medium,
              customColor: _getTypeColor(theme),
              child: Text(widget.primaryAction!.label),
            ),
        ],
      ),
    );
  }

  Widget _buildDefaultActions(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          AnimatedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: AnimatedButtonStyle.filled,
            size: AnimatedButtonSize.medium,
            customColor: _getTypeColor(theme),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Color _getTypeColor(ThemeData theme) {
    switch (widget.type) {
      case ErrorType.info:
        return theme.colorScheme.primary;
      case ErrorType.success:
        return theme.successColor;
      case ErrorType.warning:
        return theme.warningColor;
      case ErrorType.error:
        return theme.colorScheme.error;
      case ErrorType.critical:
        return const Color(0xFFB71C1C);
    }
  }

  IconData _getTypeIcon() {
    switch (widget.type) {
      case ErrorType.info:
        return Icons.info_outline;
      case ErrorType.success:
        return Icons.check_circle_outline;
      case ErrorType.warning:
        return Icons.warning_amber_outlined;
      case ErrorType.error:
        return Icons.error_outline;
      case ErrorType.critical:
        return Icons.dangerous_outlined;
    }
  }
}

/// Dialog action configuration
class DialogAction {
  const DialogAction({
    required this.label,
    this.onPressed,
    this.style,
    this.dismissOnTap = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final AnimatedButtonStyle? style;
  final bool dismissOnTap;
}

/// Error dialog types
enum ErrorType {
  info,
  success,
  warning,
  error,
  critical,
}

/// Quick show methods for different error types
extension ErrorDialogExtensions on ErrorDialog {
  static Future<T?> showInfo<T>({
    required BuildContext context,
    required String title,
    required String message,
    DialogAction? primaryAction,
    String? details,
  }) {
    return ErrorDialog.show<T>(
      context: context,
      title: title,
      message: message,
      type: ErrorType.info,
      primaryAction: primaryAction,
      details: details,
    );
  }

  static Future<T?> showSuccess<T>({
    required BuildContext context,
    required String title,
    required String message,
    DialogAction? primaryAction,
  }) {
    return ErrorDialog.show<T>(
      context: context,
      title: title,
      message: message,
      type: ErrorType.success,
      primaryAction: primaryAction,
    );
  }

  static Future<T?> showWarning<T>({
    required BuildContext context,
    required String title,
    required String message,
    DialogAction? primaryAction,
    DialogAction? secondaryAction,
    String? details,
  }) {
    return ErrorDialog.show<T>(
      context: context,
      title: title,
      message: message,
      type: ErrorType.warning,
      primaryAction: primaryAction,
      secondaryAction: secondaryAction,
      details: details,
    );
  }

  static Future<T?> showError<T>({
    required BuildContext context,
    required String title,
    required String message,
    DialogAction? primaryAction,
    DialogAction? secondaryAction,
    String? details,
    bool showDetails = false,
  }) {
    return ErrorDialog.show<T>(
      context: context,
      title: title,
      message: message,
      type: ErrorType.error,
      primaryAction: primaryAction,
      secondaryAction: secondaryAction,
      details: details,
      showDetails: showDetails,
    );
  }

  static Future<T?> showCritical<T>({
    required BuildContext context,
    required String title,
    required String message,
    DialogAction? primaryAction,
    String? details,
    bool showDetails = true,
    bool canDismiss = false,
  }) {
    return ErrorDialog.show<T>(
      context: context,
      title: title,
      message: message,
      type: ErrorType.critical,
      primaryAction: primaryAction,
      details: details,
      showDetails: showDetails,
      canDismiss: canDismiss,
      barrierDismissible: false,
    );
  }
}