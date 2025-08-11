import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:responsive_framework/responsive_framework.dart';

import 'routes.dart';
import '../presentation/screens/splash_screen.dart';
import '../presentation/screens/login_screen.dart';
import '../presentation/screens/home_screen.dart';
import '../presentation/screens/audit_count_screen.dart';
import '../presentation/screens/purchase_bill_screen.dart';
import '../presentation/screens/products_screen.dart';
import '../presentation/screens/reports_screen.dart';
import '../presentation/screens/settings_screen.dart';
import '../core/services/service_locator.dart';

/// Custom route transition animations
enum RouteTransitionType {
  fade,
  slide,
  slideUp,
  slideDown,
  scale,
  rotation,
  custom,
}

/// Configuration for route transitions
class RouteTransitionConfig {
  const RouteTransitionConfig({
    this.type = RouteTransitionType.slide,
    this.duration = const Duration(milliseconds: 300),
    this.reverseDuration = const Duration(milliseconds: 250),
    this.curve = Curves.easeInOut,
    this.reverseCurve = Curves.easeInOut,
    this.maintainState = true,
    this.fullScreenDialog = false,
  });

  final RouteTransitionType type;
  final Duration duration;
  final Duration reverseDuration;
  final Curve curve;
  final Curve reverseCurve;
  final bool maintainState;
  final bool fullScreenDialog;
}

/// Authentication guard for protected routes
class AuthGuard {
  static bool isAuthenticated() {
    // In demo mode, always return true for easy navigation
    return true;
  }

  static bool canAccess(String route) {
    if (!AppRoutes.requiresAuthentication(route)) {
      return true;
    }
    return isAuthenticated();
  }

  static String getRedirectRoute(String intendedRoute) {
    if (!canAccess(intendedRoute)) {
      return AppRoutes.login;
    }
    return intendedRoute;
  }
}

/// Route generator with animation support and guards
class AppRouter {
  static Route<dynamic> generateRoute(RouteSettings settings) {
    final String routeName = settings.name ?? AppRoutes.splash;
    final Object? arguments = settings.arguments;

    // Apply authentication guard
    final String finalRoute = AuthGuard.getRedirectRoute(routeName);
    
    // Store intended route for post-login redirect
    if (finalRoute != routeName && finalRoute == AppRoutes.login) {
      _storeIntendedRoute(routeName);
    }

    return _buildRoute(finalRoute, arguments);
  }

  static Route<dynamic> _buildRoute(String routeName, Object? arguments) {
    Widget screen;
    RouteTransitionConfig config;

    switch (routeName) {
      case AppRoutes.splash:
        screen = const SplashScreen();
        config = const RouteTransitionConfig(
          type: RouteTransitionType.fade,
          duration: Duration(milliseconds: 500),
        );
        break;

      case AppRoutes.login:
        screen = const LoginScreen();
        config = const RouteTransitionConfig(
          type: RouteTransitionType.slideUp,
          duration: Duration(milliseconds: 400),
        );
        break;

      case AppRoutes.biometricSetup:
        screen = _buildPlaceholderScreen('Biometric Setup');
        config = const RouteTransitionConfig(
          type: RouteTransitionType.slide,
        );
        break;

      case AppRoutes.dashboard:
      case AppRoutes.home:
        screen = const HomeScreen();
        config = const RouteTransitionConfig(
          type: RouteTransitionType.fade,
          duration: Duration(milliseconds: 250),
        );
        break;

      case AppRoutes.auditCount:
        screen = const AuditCountScreen();
        config = const RouteTransitionConfig(
          type: RouteTransitionType.slide,
        );
        break;

      case AppRoutes.purchaseBill:
        screen = const PurchaseBillScreen();
        config = const RouteTransitionConfig(
          type: RouteTransitionType.slide,
        );
        break;

      case AppRoutes.products:
      case AppRoutes.productList:
        screen = const ProductsScreen();
        config = const RouteTransitionConfig(
          type: RouteTransitionType.slide,
        );
        break;

      case AppRoutes.pos:
        screen = _buildPlaceholderScreen('Point of Sale');
        config = const RouteTransitionConfig(
          type: RouteTransitionType.slide,
        );
        break;

      case AppRoutes.inventory:
        screen = _buildPlaceholderScreen('Inventory');
        config = const RouteTransitionConfig(
          type: RouteTransitionType.slide,
        );
        break;

      case AppRoutes.reports:
        screen = const ReportsScreen();
        config = const RouteTransitionConfig(
          type: RouteTransitionType.slide,
        );
        break;

      case AppRoutes.settings:
        screen = const SettingsScreen();
        config = const RouteTransitionConfig(
          type: RouteTransitionType.slide,
        );
        break;

      case AppRoutes.error:
        screen = _buildErrorScreen(arguments as String?);
        config = const RouteTransitionConfig(
          type: RouteTransitionType.fade,
        );
        break;

      case AppRoutes.offline:
        screen = _buildOfflineScreen();
        config = const RouteTransitionConfig(
          type: RouteTransitionType.fade,
        );
        break;

      case AppRoutes.maintenance:
        screen = _buildMaintenanceScreen();
        config = const RouteTransitionConfig(
          type: RouteTransitionType.fade,
        );
        break;

      default:
        screen = _buildNotFoundScreen(routeName);
        config = const RouteTransitionConfig(
          type: RouteTransitionType.fade,
        );
    }

    return _createAnimatedRoute(screen, config, settings: RouteSettings(name: routeName));
  }

  static PageRouteBuilder _createAnimatedRoute(
    Widget screen,
    RouteTransitionConfig config, {
    RouteSettings? settings,
  }) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => screen,
      transitionDuration: config.duration,
      reverseTransitionDuration: config.reverseDuration,
      maintainState: config.maintainState,
      fullscreenDialog: config.fullScreenDialog,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return _buildTransition(
          child,
          animation,
          secondaryAnimation,
          config,
        );
      },
    );
  }

  static Widget _buildTransition(
    Widget child,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    RouteTransitionConfig config,
  ) {
    switch (config.type) {
      case RouteTransitionType.fade:
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: config.curve,
          ),
          child: child,
        );

      case RouteTransitionType.slide:
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1.0, 0.0),
            end: Offset.zero,
          ).animate(CurvedAnimation(
            parent: animation,
            curve: config.curve,
          )),
          child: child,
        );

      case RouteTransitionType.slideUp:
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.0, 1.0),
            end: Offset.zero,
          ).animate(CurvedAnimation(
            parent: animation,
            curve: config.curve,
          )),
          child: child,
        );

      case RouteTransitionType.slideDown:
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.0, -1.0),
            end: Offset.zero,
          ).animate(CurvedAnimation(
            parent: animation,
            curve: config.curve,
          )),
          child: child,
        );

      case RouteTransitionType.scale:
        return ScaleTransition(
          scale: CurvedAnimation(
            parent: animation,
            curve: config.curve,
          ),
          child: child,
        );

      case RouteTransitionType.rotation:
        return RotationTransition(
          turns: CurvedAnimation(
            parent: animation,
            curve: config.curve,
          ),
          child: child,
        );

      case RouteTransitionType.custom:
        // Custom animations can be implemented here
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: config.curve,
          ),
          child: child,
        );
    }
  }

  // Helper methods for placeholder screens (will be replaced with actual screens)
  static Widget _buildPlaceholderScreen(String title) {
    return ResponsiveBreakpoints.of(Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: Text(title),
          elevation: 0,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.construction,
                size: 64,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                '$title Screen',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Coming Soon',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ).animate().fadeIn(duration: 400.ms).moveY(begin: 30, duration: 400.ms),
        ),
      ),
    ));
  }

  static Widget _buildErrorScreen(String? error) {
    return ResponsiveBreakpoints.of(Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: const Text('Error'),
          backgroundColor: Theme.of(context).colorScheme.error,
          foregroundColor: Theme.of(context).colorScheme.onError,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 16),
                Text(
                  'Something went wrong',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.splash),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Restart App'),
                ),
              ],
            ).animate().fadeIn(duration: 400.ms).moveY(begin: 30, duration: 400.ms),
          ),
        ),
      ),
    ));
  }

  static Widget _buildOfflineScreen() {
    return ResponsiveBreakpoints.of(Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.wifi_off,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 16),
                Text(
                  'No Internet Connection',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Please check your connection and try again',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.splash),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again'),
                ),
              ],
            ).animate().fadeIn(duration: 400.ms).moveY(begin: 30, duration: 400.ms),
          ),
        ),
      ),
    ));
  }

  static Widget _buildMaintenanceScreen() {
    return ResponsiveBreakpoints.of(Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.build,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Under Maintenance',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'We\'re working to improve your experience.\nPlease try again later.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ).animate().fadeIn(duration: 400.ms).moveY(begin: 30, duration: 400.ms),
          ),
        ),
      ),
    ));
  }

  static Widget _buildNotFoundScreen(String routeName) {
    return ResponsiveBreakpoints.of(Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: const Text('Page Not Found'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.search_off,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 16),
                Text(
                  '404 - Page Not Found',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'The page "$routeName" could not be found.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.dashboard),
                  icon: const Icon(Icons.home),
                  label: const Text('Go Home'),
                ),
              ],
            ).animate().fadeIn(duration: 400.ms).moveY(begin: 30, duration: 400.ms),
          ),
        ),
      ),
    ));
  }

  // Store intended route for post-login redirect
  static String? _intendedRoute;
  
  static void _storeIntendedRoute(String route) {
    _intendedRoute = route;
  }

  static String? getIntendedRoute() {
    final route = _intendedRoute;
    _intendedRoute = null; // Clear after retrieval
    return route;
  }

  // Deep linking support
  static Route<dynamic> handleDeepLink(String link) {
    // Parse the deep link and extract route information
    final uri = Uri.parse(link);
    final route = uri.path;
    
    if (AppRoutes.allRoutes.contains(route)) {
      return generateRoute(RouteSettings(name: route));
    }
    
    return generateRoute(RouteSettings(name: AppRoutes.error));
  }

  // Navigation helpers
  static Future<T?> pushNamed<T extends Object?>(
    BuildContext context,
    String routeName, {
    Object? arguments,
  }) {
    return Navigator.pushNamed<T>(context, routeName, arguments: arguments);
  }

  static Future<T?> pushReplacementNamed<T extends Object?, TO extends Object?>(
    BuildContext context,
    String routeName, {
    Object? arguments,
    TO? result,
  }) {
    return Navigator.pushReplacementNamed<T, TO>(
      context,
      routeName,
      arguments: arguments,
      result: result,
    );
  }

  static Future<T?> pushNamedAndClearStack<T extends Object?>(
    BuildContext context,
    String routeName, {
    Object? arguments,
  }) {
    return Navigator.pushNamedAndRemoveUntil<T>(
      context,
      routeName,
      (route) => false,
      arguments: arguments,
    );
  }

  // Responsive navigation based on screen size
  static Future<T?> responsiveNavigate<T extends Object?>(
    BuildContext context,
    String routeName, {
    Object? arguments,
    bool replaceOnLarge = false,
  }) {
    final responsive = ResponsiveBreakpoints.of(context);
    
    if (responsive.largerThan(TABLET) && replaceOnLarge) {
      return pushReplacementNamed<T, void>(context, routeName, arguments: arguments);
    } else {
      return pushNamed<T>(context, routeName, arguments: arguments);
    }
  }
}