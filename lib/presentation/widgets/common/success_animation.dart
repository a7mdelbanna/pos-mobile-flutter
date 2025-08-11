import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../config/app_theme.dart';

/// Animated success indicator with checkmark and celebration effects
class SuccessAnimation extends StatefulWidget {
  const SuccessAnimation({
    super.key,
    this.size = 80.0,
    this.color,
    this.backgroundColor,
    this.duration = const Duration(milliseconds: 1500),
    this.autoStart = true,
    this.showParticles = true,
    this.onComplete,
  });

  final double size;
  final Color? color;
  final Color? backgroundColor;
  final Duration duration;
  final bool autoStart;
  final bool showParticles;
  final VoidCallback? onComplete;

  @override
  State<SuccessAnimation> createState() => _SuccessAnimationState();
}

class _SuccessAnimationState extends State<SuccessAnimation>
    with TickerProviderStateMixin {
  
  late AnimationController _mainController;
  late AnimationController _particleController;
  late AnimationController _pulseController;
  
  late Animation<double> _scaleAnimation;
  late Animation<double> _checkmarkAnimation;
  late Animation<double> _circleAnimation;
  late Animation<double> _particleAnimation;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    
    if (widget.autoStart) {
      _startAnimation();
    }
  }

  void _initializeAnimations() {
    _mainController = AnimationController(
      duration: widget.duration,
      vsync: this,
    );

    _particleController = AnimationController(
      duration: Duration(milliseconds: widget.duration.inMilliseconds ~/ 2),
      vsync: this,
    );

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    // Main scale animation
    _scaleAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.0, 0.6, curve: Curves.elasticOut),
    ));

    // Circle background animation
    _circleAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
    ));

    // Checkmark drawing animation
    _checkmarkAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.3, 0.8, curve: Curves.easeInOut),
    ));

    // Particle explosion animation
    _particleAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _particleController,
      curve: Curves.easeOut,
    ));

    // Pulse animation
    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.1,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    // Listen for animation completion
    _mainController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onComplete?.call();
        _pulseController.repeat(reverse: true);
        
        if (widget.showParticles) {
          Future.delayed(const Duration(milliseconds: 200), () {
            if (mounted) {
              _particleController.forward();
            }
          });
        }
      }
    });
  }

  void _startAnimation() {
    HapticFeedback.lightImpact();
    _mainController.forward();
  }

  void start() => _startAnimation();
  void reset() {
    _mainController.reset();
    _particleController.reset();
    _pulseController.reset();
  }

  @override
  void dispose() {
    _mainController.dispose();
    _particleController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = widget.color ?? theme.successColor;
    final bgColor = widget.backgroundColor ?? theme.colorScheme.surface;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Particle effects
          if (widget.showParticles) _buildParticles(primaryColor),
          
          // Main success circle
          _buildSuccessCircle(primaryColor, bgColor),
          
          // Checkmark
          _buildCheckmark(primaryColor),
        ],
      ),
    );
  }

  Widget _buildParticles(Color color) {
    return AnimatedBuilder(
      animation: _particleAnimation,
      builder: (context, child) {
        if (_particleAnimation.value == 0.0) {
          return const SizedBox.shrink();
        }

        return SizedBox(
          width: widget.size * 2,
          height: widget.size * 2,
          child: CustomPaint(
            painter: ParticlePainter(
              progress: _particleAnimation.value,
              color: color,
              particleCount: 12,
            ),
          ),
        );
      },
    );
  }

  Widget _buildSuccessCircle(Color primaryColor, Color backgroundColor) {
    return AnimatedBuilder(
      animation: Listenable.merge([_scaleAnimation, _circleAnimation, _pulseController]),
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value * _pulseAnimation.value,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(_circleAnimation.value),
              shape: BoxShape.circle,
              boxShadow: _circleAnimation.value > 0
                  ? [
                      BoxShadow(
                        color: primaryColor.withOpacity(0.3),
                        blurRadius: 12 * _circleAnimation.value,
                        spreadRadius: 2 * _circleAnimation.value,
                      ),
                    ]
                  : null,
            ),
          ),
        );
      },
    );
  }

  Widget _buildCheckmark(Color color) {
    return AnimatedBuilder(
      animation: Listenable.merge([_scaleAnimation, _checkmarkAnimation]),
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: SizedBox(
            width: widget.size * 0.6,
            height: widget.size * 0.6,
            child: CustomPaint(
              painter: CheckmarkPainter(
                progress: _checkmarkAnimation.value,
                color: Colors.white,
                strokeWidth: 3.0,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Custom painter for animated checkmark
class CheckmarkPainter extends CustomPainter {
  CheckmarkPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress == 0.0) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path();
    
    // Define checkmark points
    final p1 = Offset(size.width * 0.2, size.height * 0.5);
    final p2 = Offset(size.width * 0.45, size.height * 0.75);
    final p3 = Offset(size.width * 0.8, size.height * 0.25);

    // Calculate total path length for animation
    final segment1Length = (p2 - p1).distance;
    final segment2Length = (p3 - p2).distance;
    final totalLength = segment1Length + segment2Length;

    final animatedLength = totalLength * progress;

    path.moveTo(p1.dx, p1.dy);

    if (animatedLength <= segment1Length) {
      // Drawing first segment
      final ratio = animatedLength / segment1Length;
      final currentPoint = Offset.lerp(p1, p2, ratio)!;
      path.lineTo(currentPoint.dx, currentPoint.dy);
    } else {
      // First segment complete, drawing second segment
      path.lineTo(p2.dx, p2.dy);
      final remainingLength = animatedLength - segment1Length;
      final ratio = remainingLength / segment2Length;
      final currentPoint = Offset.lerp(p2, p3, ratio)!;
      path.lineTo(currentPoint.dx, currentPoint.dy);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(CheckmarkPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

/// Custom painter for particle effects
class ParticlePainter extends CustomPainter {
  ParticlePainter({
    required this.progress,
    required this.color,
    required this.particleCount,
  });

  final double progress;
  final Color color;
  final int particleCount;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress == 0.0) return;

    final paint = Paint()
      ..style = PaintingStyle.fill;

    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;

    for (int i = 0; i < particleCount; i++) {
      final angle = (i / particleCount) * 2 * math.pi;
      final distance = maxRadius * progress;
      final opacity = (1.0 - progress).clamp(0.0, 1.0);
      
      final x = center.dx + math.cos(angle) * distance;
      final y = center.dy + math.sin(angle) * distance;
      
      paint.color = color.withOpacity(opacity);
      
      // Draw particle as small circle
      canvas.drawCircle(
        Offset(x, y),
        2.0 * (1.0 - progress) + 1.0,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(ParticlePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

/// Success animation widget with text
class SuccessAnimationWithText extends StatelessWidget {
  const SuccessAnimationWithText({
    super.key,
    required this.message,
    this.title,
    this.size = 80.0,
    this.color,
    this.duration = const Duration(milliseconds: 1500),
    this.autoStart = true,
    this.showParticles = true,
    this.onComplete,
  });

  final String message;
  final String? title;
  final double size;
  final Color? color;
  final Duration duration;
  final bool autoStart;
  final bool showParticles;
  final VoidCallback? onComplete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SuccessAnimation(
          size: size,
          color: color,
          duration: duration,
          autoStart: autoStart,
          showParticles: showParticles,
          onComplete: onComplete,
        ),
        
        SizedBox(height: AppSpacing.lg),
        
        if (title != null) ...[
          Text(
            title!,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: color ?? theme.successColor,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          )
              .animate()
              .fadeIn(delay: 800.ms, duration: 600.ms)
              .moveY(begin: 20, duration: 600.ms),
          
          SizedBox(height: AppSpacing.sm),
        ],
        
        Text(
          message,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
          textAlign: TextAlign.center,
        )
            .animate()
            .fadeIn(delay: 1000.ms, duration: 600.ms)
            .moveY(begin: 20, duration: 600.ms),
      ],
    );
  }
}

/// Floating success message with animation
class SuccessSnackBar {
  static void show({
    required BuildContext context,
    required String message,
    String? title,
    Duration duration = const Duration(seconds: 3),
    Color? backgroundColor,
    Color? textColor,
  }) {
    final theme = Theme.of(context);
    final bgColor = backgroundColor ?? theme.successColor;
    final txtColor = textColor ?? Colors.white;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: txtColor.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check,
                color: txtColor,
                size: 16,
              ),
            ),
            
            SizedBox(width: AppSpacing.sm),
            
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title != null) ...[
                    Text(
                      title,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: txtColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: txtColor.withOpacity(0.9),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: bgColor,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        action: SnackBarAction(
          label: 'OK',
          textColor: txtColor,
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
          },
        ),
      ),
    );

    HapticFeedback.lightImpact();
  }
}