import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:responsive_framework/responsive_framework.dart';
import 'package:logger/logger.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'dart:io';

import 'config/app_theme.dart';
import 'config/app_router.dart';
import 'config/routes.dart';
import 'core/services/service_locator.dart';
import 'core/services/mock_service_locator.dart';

/// Global app configuration
class AppConfig {
  static const String appName = 'POS Mobile';
  static const String appVersion = '1.0.0 (Demo)';
  static const bool enableDevicePreview = false;
  static const bool enableLogging = true;
  static const bool enableMockMode = true; // Enable mock mode by default
}

/// Main entry point
void main() async {
  // Ensure Flutter bindings are initialized
  WidgetsFlutterBinding.ensureInitialized();
  
  // Set up error handling
  await _setupErrorHandling();
  
  // Initialize core services
  await _initializeCoreServices();
  
  // Set system UI overlay style
  _configureSystemUI();
  
  // Run the app
  runApp(const POSMobileApp());
}

/// Configure global error handling
Future<void> _setupErrorHandling() async {
  final logger = Logger(
    printer: PrettyPrinter(
      methodCount: 2,
      errorMethodCount: 8,
      lineLength: 120,
      colors: true,
      printEmojis: true,
      printTime: true,
    ),
  );

  // Handle Flutter errors
  FlutterError.onError = (FlutterErrorDetails details) {
    logger.e(
      'Flutter Error',
      error: details.exception,
      stackTrace: details.stack,
    );
    
    // In debug mode, show the error screen
    if (!kReleaseMode) {
      FlutterError.presentError(details);
    }
  };

  // Handle platform errors
  PlatformDispatcher.instance.onError = (error, stack) {
    logger.e(
      'Platform Error',
      error: error,
      stackTrace: stack,
    );
    return true;
  };
}

/// Initialize core application services
Future<void> _initializeCoreServices() async {
  try {
    // Initialize Hive for local storage
    await Hive.initFlutter();
    
    if (AppConfig.enableMockMode) {
      // Initialize mock service locator for demo mode
      await MockServiceLocator.instance.initializeMockMode(
        config: const ServiceLocatorConfig(
          enableLogging: AppConfig.enableLogging,
          enableHealthChecks: false, // Disable for simplicity in demo mode
          allowOverrides: true,
        ),
      );
      
      // Perform mock login to simulate authenticated state
      await MockServiceLocator.instance.mockLogin();
      
      Logger().i('Mock services initialized successfully - DEMO MODE ACTIVE');
    } else {
      // Initialize real service locator (for production)
      await serviceLocator.initialize(
        config: const ServiceLocatorConfig(
          enableLogging: AppConfig.enableLogging,
          enableHealthChecks: true,
          healthCheckInterval: Duration(seconds: 30),
        ),
      );
      
      Logger().i('Production services initialized successfully');
    }
    
  } catch (e, stackTrace) {
    Logger().e(
      'Failed to initialize core services',
      error: e,
      stackTrace: stackTrace,
    );
    rethrow;
  }
}

/// Configure system UI styling
void _configureSystemUI() {
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  
  // Set preferred orientations
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
}

/// Root application widget
class POSMobileApp extends StatefulWidget {
  const POSMobileApp({super.key});

  @override
  State<POSMobileApp> createState() => _POSMobileAppState();
}

class _POSMobileAppState extends State<POSMobileApp> with WidgetsBindingObserver {
  final Logger _logger = Logger();
  AppThemeMode _themeMode = AppThemeMode.system;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadThemePreference();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    switch (state) {
      case AppLifecycleState.resumed:
        _logger.d('App resumed');
        break;
      case AppLifecycleState.paused:
        _logger.d('App paused');
        break;
      case AppLifecycleState.detached:
        _logger.d('App detached');
        _cleanupServices();
        break;
      case AppLifecycleState.hidden:
        _logger.d('App hidden');
        break;
      case AppLifecycleState.inactive:
        _logger.d('App inactive');
        break;
    }
  }

  Future<void> _loadThemePreference() async {
    try {
      // TODO: Load theme preference from storage
      // For now, use system theme
      setState(() {
        _themeMode = AppThemeMode.system;
      });
    } catch (e) {
      _logger.w('Failed to load theme preference: $e');
    }
  }

  void _cleanupServices() {
    if (AppConfig.enableMockMode) {
      MockServiceLocator.instance.dispose();
    } else {
      serviceLocator.dispose();
    }
    Hive.close();
  }

  ThemeData _getThemeData(Brightness brightness) {
    switch (_themeMode) {
      case AppThemeMode.light:
        return AppTheme.light;
      case AppThemeMode.dark:
        return AppTheme.dark;
      case AppThemeMode.lightHighContrast:
        return AppTheme.lightHighContrast;
      case AppThemeMode.darkHighContrast:
        return AppTheme.darkHighContrast;
      case AppThemeMode.system:
        return brightness == Brightness.dark
            ? AppTheme.dark
            : AppTheme.light;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBreakpoints(
      breakpoints: AppBreakpoints.responsiveBreakpoints.breakpoints,
      child: Builder(
        builder: (context) {
          return MaterialApp(
            // App metadata
            title: AppConfig.appName,
            debugShowCheckedModeBanner: false,
            
            // Theme configuration
            theme: _getThemeData(Brightness.light),
            darkTheme: _getThemeData(Brightness.dark),
            themeMode: _getSystemThemeMode(),
            
            // Responsive configuration
            builder: (context, child) => ResponsiveBreakpoints.builder(
              child: _buildAppWithErrorBoundary(child),
              breakpoints: AppBreakpoints.responsiveBreakpoints.breakpoints,
            ),
            
            // Navigation configuration
            onGenerateRoute: AppRouter.generateRoute,
            initialRoute: AppConfig.enableMockMode ? AppRoutes.home : AppRoutes.splash,
            
            // Localization support
            supportedLocales: const [
              Locale('en', 'US'),
            ],
            
            // Performance optimizations
            checkerboardRasterCacheImages: false,
            checkerboardOffscreenLayers: false,
            showPerformanceOverlay: false,
          );
        },
      ),
    );
  }

  ThemeMode _getSystemThemeMode() {
    switch (_themeMode) {
      case AppThemeMode.light:
      case AppThemeMode.lightHighContrast:
        return ThemeMode.light;
      case AppThemeMode.dark:
      case AppThemeMode.darkHighContrast:
        return ThemeMode.dark;
      case AppThemeMode.system:
        return ThemeMode.system;
    }
  }

  Widget _buildAppWithErrorBoundary(Widget? child) {
    return ErrorBoundary(
      child: child ?? const SizedBox.shrink(),
      onError: (error, stackTrace) {
        _logger.e(
          'App-level error caught',
          error: error,
          stackTrace: stackTrace,
        );
      },
    );
  }
}

/// Global error boundary widget
class ErrorBoundary extends StatefulWidget {
  const ErrorBoundary({
    super.key,
    required this.child,
    this.onError,
  });

  final Widget child;
  final void Function(Object error, StackTrace stackTrace)? onError;

  @override
  State<ErrorBoundary> createState() => _ErrorBoundaryState();
}

class _ErrorBoundaryState extends State<ErrorBoundary> {
  Object? _error;
  StackTrace? _stackTrace;

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return _buildErrorWidget(context);
    }
    
    return widget.child;
  }

  Widget _buildErrorWidget(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: theme.colorScheme.errorContainer,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: theme.colorScheme.onErrorContainer,
                ),
                const SizedBox(height: 24),
                Text(
                  'Something went wrong',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  'The application encountered an unexpected error. Please restart the app.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: () {
                    // Restart the app by clearing error and rebuilding
                    setState(() {
                      _error = null;
                      _stackTrace = null;
                    });
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Restart App'),
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.onErrorContainer,
                    foregroundColor: theme.colorScheme.errorContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    
    // Catch errors in the widget tree
    FlutterError.onError = (FlutterErrorDetails details) {
      if (mounted) {
        setState(() {
          _error = details.exception;
          _stackTrace = details.stack;
        });
        
        widget.onError?.call(details.exception, details.stack ?? StackTrace.current);
      }
    };
  }
}

/// Device information helper
class DeviceInfoHelper {
  static Future<Map<String, dynamic>> getDeviceInfo() async {
    final deviceInfo = DeviceInfoPlugin();
    
    if (Platform.isAndroid) {
      final androidInfo = await deviceInfo.androidInfo;
      return {
        'platform': 'Android',
        'model': androidInfo.model,
        'version': androidInfo.version.release,
        'sdk': androidInfo.version.sdkInt,
      };
    } else if (Platform.isIOS) {
      final iosInfo = await deviceInfo.iosInfo;
      return {
        'platform': 'iOS',
        'model': iosInfo.model,
        'version': iosInfo.systemVersion,
        'name': iosInfo.name,
      };
    }
    
    return {
      'platform': 'Unknown',
      'model': 'Unknown',
      'version': 'Unknown',
    };
  }
}

/// Release/debug mode check
bool get kReleaseMode {
  bool isRelease = true;
  assert(() {
    isRelease = false;
    return true;
  }());
  return isRelease;
}