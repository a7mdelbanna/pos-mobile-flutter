import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:responsive_framework/responsive_framework.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:logger/logger.dart';

import '../../config/routes.dart';
import '../../config/app_theme.dart';
import '../../core/services/service_locator.dart';
import '../../core/agents/master_orchestrator_agent.dart';

/// Splash screen with animated logo, loading progress, and agent initialization
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  
  // Animation controllers
  late AnimationController _logoController;
  late AnimationController _progressController;
  late AnimationController _pulseController;
  
  // Animation values
  late Animation<double> _logoScale;
  late Animation<double> _logoOpacity;
  late Animation<double> _progressValue;
  late Animation<double> _pulseScale;
  
  // State variables
  String _statusText = 'Initializing...';
  double _progress = 0.0;
  bool _hasError = false;
  String? _errorMessage;
  bool _isConnected = true;
  
  // Services
  final Logger _logger = Logger();
  Timer? _minimumDisplayTimer;
  Timer? _timeoutTimer;
  
  // Initialization steps
  final List<InitializationStep> _initSteps = [
    InitializationStep('Checking connectivity...', 0.1),
    InitializationStep('Starting services...', 0.3),
    InitializationStep('Initializing agents...', 0.6),
    InitializationStep('Loading configurations...', 0.8),
    InitializationStep('Ready to launch!', 1.0),
  ];
  
  int _currentStepIndex = 0;
  
  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _startInitialization();
  }
  
  void _initializeAnimations() {
    // Logo animation controller
    _logoController = AnimationController(
      duration: AppAnimations.slow,
      vsync: this,
    );
    
    // Progress animation controller
    _progressController = AnimationController(
      duration: AppAnimations.standard,
      vsync: this,
    );
    
    // Pulse animation controller
    _pulseController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    );
    
    // Logo animations
    _logoScale = Tween<double>(
      begin: 0.5,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _logoController,
      curve: AppAnimations.elastic,
    ));
    
    _logoOpacity = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _logoController,
      curve: AppAnimations.easeOut,
    ));
    
    // Progress animation
    _progressValue = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _progressController,
      curve: AppAnimations.easeInOut,
    ));
    
    // Pulse animation
    _pulseScale = Tween<double>(
      begin: 0.95,
      end: 1.05,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: AppAnimations.easeInOut,
    ));
    
    // Start animations
    _logoController.forward();
    _pulseController.repeat(reverse: true);
  }
  
  Future<void> _startInitialization() async {
    try {
      // Set minimum display time
      _minimumDisplayTimer = Timer(const Duration(seconds: 2), () {});
      
      // Set timeout for initialization
      _timeoutTimer = Timer(const Duration(seconds: 30), () {
        if (mounted && !_hasError) {
          _handleError('Initialization timeout. Please restart the application.');
        }
      });
      
      // Start initialization steps
      await _performInitializationSteps();
      
      // Wait for minimum display time
      await _minimumDisplayTimer!.asFuture();
      
      // Navigate to next screen
      if (mounted && !_hasError) {
        _navigateToNextScreen();
      }
      
    } catch (e, stackTrace) {
      _logger.e('Splash screen initialization failed', error: e, stackTrace: stackTrace);
      _handleError('Failed to initialize application: ${e.toString()}');
    }
  }
  
  Future<void> _performInitializationSteps() async {
    for (int i = 0; i < _initSteps.length; i++) {
      if (!mounted || _hasError) return;
      
      final step = _initSteps[i];
      _currentStepIndex = i;
      
      setState(() {
        _statusText = step.description;
      });
      
      // Animate progress
      _progressController.animateTo(step.progress);
      setState(() {
        _progress = step.progress;
      });
      
      // Perform the actual initialization work
      await _executeInitializationStep(i);
      
      // Small delay between steps for smooth animation
      await Future.delayed(const Duration(milliseconds: 300));
    }
  }
  
  Future<void> _executeInitializationStep(int stepIndex) async {
    try {
      switch (stepIndex) {
        case 0:
          await _checkConnectivity();
          break;
        case 1:
          await _initializeServices();
          break;
        case 2:
          await _initializeAgents();
          break;
        case 3:
          await _loadConfigurations();
          break;
        case 4:
          // Final step - ready to launch
          await Future.delayed(const Duration(milliseconds: 500));
          break;
      }
    } catch (e) {
      throw Exception('Step ${stepIndex + 1} failed: $e');
    }
  }
  
  Future<void> _checkConnectivity() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      _isConnected = !connectivityResult.contains(ConnectivityResult.none);
      
      if (!_isConnected) {
        _logger.w('No internet connection detected');
        // Continue anyway - app should work offline
      }
    } catch (e) {
      _logger.w('Connectivity check failed: $e');
      // Assume connected and continue
      _isConnected = true;
    }
  }
  
  Future<void> _initializeServices() async {
    try {
      // Initialize service locator if not already initialized
      if (!serviceLocator.isRegistered<MasterOrchestratorAgent>()) {
        await serviceLocator.initialize(
          config: const ServiceLocatorConfig(
            enableLogging: true,
            enableHealthChecks: true,
          ),
        );
        _logger.i('Service locator initialized');
      }
    } catch (e) {
      _logger.e('Service initialization failed: $e');
      rethrow;
    }
  }
  
  Future<void> _initializeAgents() async {
    try {
      // Get orchestrator and ensure it's running
      final orchestrator = serviceLocator.get<MasterOrchestratorAgent>();
      
      // Check if orchestrator is healthy
      final health = await orchestrator.performHealthCheck();
      if (!health.isOperational) {
        throw Exception('Master orchestrator is not operational');
      }
      
      _logger.i('Agents initialized successfully');
    } catch (e) {
      _logger.e('Agent initialization failed: $e');
      rethrow;
    }
  }
  
  Future<void> _loadConfigurations() async {
    try {
      // Load app configurations, user preferences, etc.
      await Future.delayed(const Duration(milliseconds: 500)); // Simulate work
      _logger.i('Configurations loaded');
    } catch (e) {
      _logger.e('Configuration loading failed: $e');
      rethrow;
    }
  }
  
  void _handleError(String message) {
    if (!mounted) return;
    
    setState(() {
      _hasError = true;
      _errorMessage = message;
      _statusText = 'Initialization failed';
    });
    
    _logger.e('Splash screen error: $message');
    
    // Stop animations
    _progressController.stop();
    _pulseController.stop();
    
    // Provide haptic feedback
    HapticFeedback.lightImpact();
  }
  
  void _navigateToNextScreen() {
    if (!mounted) return;
    
    // Provide success haptic feedback
    HapticFeedback.lightImpact();
    
    // Navigate to login screen
    Navigator.pushReplacementNamed(context, AppRoutes.login);
  }
  
  void _retryInitialization() {
    setState(() {
      _hasError = false;
      _errorMessage = null;
      _statusText = 'Retrying...';
      _progress = 0.0;
      _currentStepIndex = 0;
    });
    
    // Reset animations
    _progressController.reset();
    _pulseController.repeat(reverse: true);
    
    // Cancel existing timers
    _minimumDisplayTimer?.cancel();
    _timeoutTimer?.cancel();
    
    // Restart initialization
    _startInitialization();
  }
  
  @override
  void dispose() {
    _logoController.dispose();
    _progressController.dispose();
    _pulseController.dispose();
    _minimumDisplayTimer?.cancel();
    _timeoutTimer?.cancel();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveBreakpoints.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    // Responsive sizing
    final logoSize = responsive.screenWidth * 0.2;
    final maxLogoSize = responsive.isMobile ? 120.0 : 160.0;
    final actualLogoSize = math.min(logoSize, maxLogoSize);
    
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: theme.brightness == Brightness.light
            ? Brightness.dark
            : Brightness.light,
        systemNavigationBarColor: colorScheme.surface,
        systemNavigationBarIconBrightness: theme.brightness == Brightness.light
            ? Brightness.dark
            : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        body: SafeArea(
          child: Container(
            width: double.infinity,
            height: double.infinity,
            padding: EdgeInsets.all(AppSpacing.getResponsiveSpacing(context, AppSpacing.lg)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(flex: 2),
                
                // Logo Section
                _buildLogo(actualLogoSize, colorScheme),
                
                SizedBox(height: AppSpacing.getResponsiveSpacing(context, AppSpacing.xl)),
                
                // App Title
                _buildAppTitle(theme, responsive),
                
                const Spacer(flex: 1),
                
                // Loading Section
                _buildLoadingSection(theme, responsive),
                
                const Spacer(flex: 1),
                
                // Connection Status
                if (!_isConnected) _buildOfflineIndicator(theme),
                
                SizedBox(height: AppSpacing.getResponsiveSpacing(context, AppSpacing.md)),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildLogo(double size, ColorScheme colorScheme) {
    return AnimatedBuilder(
      animation: _logoController,
      builder: (context, child) {
        return AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            return Transform.scale(
              scale: _logoScale.value * _pulseScale.value,
              child: Opacity(
                opacity: _logoOpacity.value,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        colorScheme.primary,
                        colorScheme.primary.withOpacity(0.8),
                        colorScheme.secondary,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(size * 0.2),
                    boxShadow: [
                      BoxShadow(
                        color: colorScheme.primary.withOpacity(0.3),
                        blurRadius: 20,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.point_of_sale,
                    size: size * 0.5,
                    color: colorScheme.onPrimary,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
  
  Widget _buildAppTitle(ThemeData theme, ResponsiveBreakpoints responsive) {
    return Column(
      children: [
        Text(
          'POS Mobile',
          style: responsive.isMobile
              ? theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                )
              : theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
        )
            .animate()
            .fadeIn(delay: 300.ms, duration: 600.ms)
            .moveY(begin: 20, duration: 600.ms),
        
        SizedBox(height: AppSpacing.sm),
        
        Text(
          'Enterprise Point of Sale',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            letterSpacing: 1.2,
          ),
        )
            .animate()
            .fadeIn(delay: 600.ms, duration: 600.ms)
            .moveY(begin: 20, duration: 600.ms),
      ],
    );
  }
  
  Widget _buildLoadingSection(ThemeData theme, ResponsiveBreakpoints responsive) {
    if (_hasError) {
      return _buildErrorSection(theme);
    }
    
    return Column(
      children: [
        // Progress Indicator
        SizedBox(
          width: responsive.isMobile ? 200 : 300,
          child: Column(
            children: [
              AnimatedBuilder(
                animation: _progressValue,
                builder: (context, child) {
                  return LinearProgressIndicator(
                    value: _progressValue.value,
                    backgroundColor: theme.colorScheme.surfaceVariant,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      theme.colorScheme.primary,
                    ),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                  );
                },
              ),
              
              SizedBox(height: AppSpacing.md),
              
              // Progress percentage
              Text(
                '${(_progress * 100).toInt()}%',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        
        SizedBox(height: AppSpacing.lg),
        
        // Status Text
        AnimatedSwitcher(
          duration: AppAnimations.standard,
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: animation.drive(
                  Tween<Offset>(
                    begin: const Offset(0, 0.3),
                    end: Offset.zero,
                  ),
                ),
                child: child,
              ),
            );
          },
          child: Text(
            _statusText,
            key: ValueKey(_statusText),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        
        SizedBox(height: AppSpacing.sm),
        
        // Step indicator dots
        _buildStepIndicator(theme),
      ],
    );
  }
  
  Widget _buildStepIndicator(ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_initSteps.length, (index) {
        final isActive = index == _currentStepIndex;
        final isCompleted = index < _currentStepIndex;
        
        return AnimatedContainer(
          duration: AppAnimations.standard,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: isActive ? 12 : 8,
          height: isActive ? 12 : 8,
          decoration: BoxDecoration(
            color: isCompleted || isActive
                ? theme.colorScheme.primary
                : theme.colorScheme.surfaceVariant,
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }
  
  Widget _buildErrorSection(ThemeData theme) {
    return Column(
      children: [
        Icon(
          Icons.error_outline,
          size: 48,
          color: theme.colorScheme.error,
        ),
        
        SizedBox(height: AppSpacing.md),
        
        Text(
          'Initialization Failed',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
        
        SizedBox(height: AppSpacing.sm),
        
        if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text(
              _errorMessage!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        
        SizedBox(height: AppSpacing.lg),
        
        FilledButton.icon(
          onPressed: _retryInitialization,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
        ),
      ],
    ).animate().fadeIn(duration: 400.ms);
  }
  
  Widget _buildOfflineIndicator(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.warningColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.warningColor.withOpacity(0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.wifi_off,
            size: 16,
            color: theme.onWarningColor,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            'Offline Mode',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.onWarningColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Represents an initialization step
class InitializationStep {
  const InitializationStep(this.description, this.progress);
  
  final String description;
  final double progress;
}