import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:responsive_framework/responsive_framework.dart';

import '../../../config/app_theme.dart';

/// Loading overlay with blur effect and animated indicators
class LoadingOverlay extends StatefulWidget {
  const LoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
    this.message,
    this.showProgress = false,
    this.progress,
    this.color,
    this.textColor,
    this.blur = 5.0,
    this.opacity = 0.8,
  });

  final bool isLoading;
  final Widget child;
  final String? message;
  final bool showProgress;
  final double? progress;
  final Color? color;
  final Color? textColor;
  final double blur;
  final double opacity;

  @override
  State<LoadingOverlay> createState() => _LoadingOverlayState();
}

class _LoadingOverlayState extends State<LoadingOverlay>
    with TickerProviderStateMixin {
  
  late AnimationController _overlayController;
  late AnimationController _pulseController;
  
  late Animation<double> _overlayOpacity;
  late Animation<double> _overlayBlur;
  late Animation<double> _pulseScale;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
  }

  void _initializeAnimations() {
    _overlayController = AnimationController(
      duration: AppAnimations.standard,
      vsync: this,
    );

    _pulseController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    );

    _overlayOpacity = Tween<double>(
      begin: 0.0,
      end: widget.opacity,
    ).animate(CurvedAnimation(
      parent: _overlayController,
      curve: AppAnimations.easeInOut,
    ));

    _overlayBlur = Tween<double>(
      begin: 0.0,
      end: widget.blur,
    ).animate(CurvedAnimation(
      parent: _overlayController,
      curve: AppAnimations.easeOut,
    ));

    _pulseScale = Tween<double>(
      begin: 0.8,
      end: 1.2,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: AppAnimations.easeInOut,
    ));

    if (widget.isLoading) {
      _showOverlay();
    }
  }

  void _showOverlay() {
    _overlayController.forward();
    _pulseController.repeat(reverse: true);
  }

  void _hideOverlay() {
    _overlayController.reverse();
    _pulseController.stop();
  }

  @override
  void didUpdateWidget(LoadingOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    if (widget.isLoading != oldWidget.isLoading) {
      if (widget.isLoading) {
        _showOverlay();
      } else {
        _hideOverlay();
      }
    }
  }

  @override
  void dispose() {
    _overlayController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        
        // Loading overlay
        AnimatedBuilder(
          animation: _overlayController,
          builder: (context, child) {
            if (!widget.isLoading && _overlayController.isDismissed) {
              return const SizedBox.shrink();
            }

            return BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: _overlayBlur.value,
                sigmaY: _overlayBlur.value,
              ),
              child: Container(
                color: (widget.color ?? Colors.black).withOpacity(_overlayOpacity.value),
                child: _buildLoadingContent(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildLoadingContent() {
    final responsive = ResponsiveBreakpoints.of(context);
    final theme = Theme.of(context);

    return Center(
      child: Container(
        constraints: BoxConstraints(
          maxWidth: responsive.isMobile ? 280 : 320,
        ),
        margin: EdgeInsets.all(
          AppSpacing.getResponsiveSpacing(context, AppSpacing.lg),
        ),
        padding: EdgeInsets.all(
          AppSpacing.getResponsiveSpacing(context, AppSpacing.lg),
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withOpacity(0.95),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.shadow.withOpacity(0.2),
              blurRadius: 20,
              spreadRadius: 4,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Loading indicator
            _buildLoadingIndicator(theme),
            
            if (widget.message != null) ...[
              SizedBox(height: AppSpacing.lg),
              
              // Loading message
              Text(
                widget.message!,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: widget.textColor ?? theme.colorScheme.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            
            // Progress bar
            if (widget.showProgress && widget.progress != null) ...[
              SizedBox(height: AppSpacing.lg),
              _buildProgressBar(theme),
            ],
          ],
        ),
      )
          .animate(target: widget.isLoading ? 1 : 0)
          .fadeIn(duration: 300.ms, curve: Curves.easeOut)
          .scale(begin: const Offset(0.8, 0.8), curve: Curves.elasticOut)
          .moveY(begin: 30, curve: Curves.easeOut),
    );
  }

  Widget _buildLoadingIndicator(ThemeData theme) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Transform.scale(
          scale: _pulseScale.value,
          child: SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(
                widget.textColor ?? theme.colorScheme.primary,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProgressBar(ThemeData theme) {
    return Column(
      children: [
        LinearProgressIndicator(
          value: widget.progress,
          backgroundColor: theme.colorScheme.surfaceVariant,
          valueColor: AlwaysStoppedAnimation<Color>(
            widget.textColor ?? theme.colorScheme.primary,
          ),
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
        ),
        
        SizedBox(height: AppSpacing.sm),
        
        Text(
          '${((widget.progress ?? 0) * 100).toInt()}%',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: widget.textColor ?? theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// Simple loading widget without overlay
class LoadingWidget extends StatefulWidget {
  const LoadingWidget({
    super.key,
    this.size = 24.0,
    this.strokeWidth = 2.0,
    this.color,
    this.message,
    this.animate = true,
  });

  final double size;
  final double strokeWidth;
  final Color? color;
  final String? message;
  final bool animate;

  @override
  State<LoadingWidget> createState() => _LoadingWidgetState();
}

class _LoadingWidgetState extends State<LoadingWidget>
    with SingleTickerProviderStateMixin {
  
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    
    if (widget.animate) {
      _controller = AnimationController(
        duration: AppAnimations.standard,
        vsync: this,
      );

      _fadeAnimation = Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(CurvedAnimation(
        parent: _controller,
        curve: AppAnimations.easeOut,
      ));

      _controller.forward();
    }
  }

  @override
  void dispose() {
    if (widget.animate) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    Widget content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: widget.size,
          height: widget.size,
          child: CircularProgressIndicator(
            strokeWidth: widget.strokeWidth,
            valueColor: AlwaysStoppedAnimation<Color>(
              widget.color ?? theme.colorScheme.primary,
            ),
          ),
        ),
        
        if (widget.message != null) ...[
          SizedBox(height: AppSpacing.sm),
          Text(
            widget.message!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );

    if (!widget.animate) return content;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return FadeTransition(
          opacity: _fadeAnimation,
          child: content,
        );
      },
    );
  }
}

/// Loading state management
class LoadingState {
  static final Map<String, bool> _loadingStates = {};
  static final Map<String, String?> _loadingMessages = {};
  static final Map<String, double?> _loadingProgress = {};

  static bool isLoading(String key) => _loadingStates[key] ?? false;
  static String? getMessage(String key) => _loadingMessages[key];
  static double? getProgress(String key) => _loadingProgress[key];

  static void setLoading(String key, bool loading, {String? message, double? progress}) {
    _loadingStates[key] = loading;
    _loadingMessages[key] = message;
    _loadingProgress[key] = progress;
  }

  static void clear(String key) {
    _loadingStates.remove(key);
    _loadingMessages.remove(key);
    _loadingProgress.remove(key);
  }

  static void clearAll() {
    _loadingStates.clear();
    _loadingMessages.clear();
    _loadingProgress.clear();
  }
}

/// Loading overlay mixin for easy integration
mixin LoadingMixin<T extends StatefulWidget> on State<T> {
  bool _isLoading = false;
  String? _loadingMessage;
  double? _loadingProgress;

  bool get isLoading => _isLoading;
  String? get loadingMessage => _loadingMessage;
  double? get loadingProgress => _loadingProgress;

  void showLoading({String? message, double? progress}) {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadingMessage = message;
        _loadingProgress = progress;
      });
    }
  }

  void updateLoading({String? message, double? progress}) {
    if (mounted && _isLoading) {
      setState(() {
        if (message != null) _loadingMessage = message;
        if (progress != null) _loadingProgress = progress;
      });
    }
  }

  void hideLoading() {
    if (mounted) {
      setState(() {
        _isLoading = false;
        _loadingMessage = null;
        _loadingProgress = null;
      });
    }
  }

  Widget buildWithLoading(Widget child, {
    String? message,
    bool showProgress = false,
    double? progress,
  }) {
    return LoadingOverlay(
      isLoading: _isLoading,
      message: message ?? _loadingMessage,
      showProgress: showProgress,
      progress: progress ?? _loadingProgress,
      child: child,
    );
  }
}