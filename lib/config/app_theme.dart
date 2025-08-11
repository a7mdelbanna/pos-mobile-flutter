import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:responsive_framework/responsive_framework.dart';

/// Material 3 color schemes for the POS application
abstract class AppColorSchemes {
  // Primary brand color
  static const Color _primarySeed = Color(0xFF1976D2); // Modern blue
  
  // Light theme color scheme
  static final ColorScheme light = ColorScheme.fromSeed(
    seedColor: _primarySeed,
    brightness: Brightness.light,
    dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot,
  ).copyWith(
    // Custom colors for POS specific elements
    tertiary: const Color(0xFF4CAF50), // Success/money green
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFFE8F5E8),
    onTertiaryContainer: const Color(0xFF1B5E20),
    
    // Error states
    error: const Color(0xFFD32F2F),
    onError: Colors.white,
    errorContainer: const Color(0xFFFFEBEE),
    onErrorContainer: const Color(0xFFB71C1C),
    
    // Warning (using existing surface variants)
    surfaceVariant: const Color(0xFFFFF3CD),
    onSurfaceVariant: const Color(0xFF856404),
  );
  
  // Dark theme color scheme
  static final ColorScheme dark = ColorScheme.fromSeed(
    seedColor: _primarySeed,
    brightness: Brightness.dark,
    dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot,
  ).copyWith(
    // Custom colors for POS specific elements
    tertiary: const Color(0xFF81C784), // Success/money green (lighter for dark)
    onTertiary: const Color(0xFF1B5E20),
    tertiaryContainer: const Color(0xFF2E7D32),
    onTertiaryContainer: const Color(0xFFC8E6C9),
    
    // Error states
    error: const Color(0xFFEF5350),
    onError: const Color(0xFF1B1B1B),
    errorContainer: const Color(0xFFD32F2F),
    onErrorContainer: const Color(0xFFFFEBEE),
    
    // Warning
    surfaceVariant: const Color(0xFF3E2723),
    onSurfaceVariant: const Color(0xFFFFC107),
  );
  
  // High contrast variants for accessibility
  static final ColorScheme lightHighContrast = ColorScheme.fromSeed(
    seedColor: _primarySeed,
    brightness: Brightness.light,
    dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
  );
  
  static final ColorScheme darkHighContrast = ColorScheme.fromSeed(
    seedColor: _primarySeed,
    brightness: Brightness.dark,
    dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
  );
}

/// Typography configuration with Google Fonts
abstract class AppTypography {
  // Base font family
  static TextTheme get _baseTextTheme => GoogleFonts.interTextTheme();
  
  // Light theme typography
  static TextTheme get lightTextTheme => _baseTextTheme.copyWith(
    // Headlines
    headlineLarge: _baseTextTheme.headlineLarge?.copyWith(
      fontSize: 32,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: -0.25,
    ),
    headlineMedium: _baseTextTheme.headlineMedium?.copyWith(
      fontSize: 28,
      fontWeight: FontWeight.w600,
      height: 1.25,
      letterSpacing: 0,
    ),
    headlineSmall: _baseTextTheme.headlineSmall?.copyWith(
      fontSize: 24,
      fontWeight: FontWeight.w600,
      height: 1.33,
      letterSpacing: 0,
    ),
    
    // Titles
    titleLarge: _baseTextTheme.titleLarge?.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      height: 1.27,
      letterSpacing: 0,
    ),
    titleMedium: _baseTextTheme.titleMedium?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w500,
      height: 1.5,
      letterSpacing: 0.15,
    ),
    titleSmall: _baseTextTheme.titleSmall?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.43,
      letterSpacing: 0.1,
    ),
    
    // Body text
    bodyLarge: _baseTextTheme.bodyLarge?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 1.5,
      letterSpacing: 0.15,
    ),
    bodyMedium: _baseTextTheme.bodyMedium?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.43,
      letterSpacing: 0.25,
    ),
    bodySmall: _baseTextTheme.bodySmall?.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.33,
      letterSpacing: 0.4,
    ),
    
    // Labels
    labelLarge: _baseTextTheme.labelLarge?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.43,
      letterSpacing: 0.1,
    ),
    labelMedium: _baseTextTheme.labelMedium?.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 1.33,
      letterSpacing: 0.5,
    ),
    labelSmall: _baseTextTheme.labelSmall?.copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      height: 1.45,
      letterSpacing: 0.5,
    ),
    
    // Display
    displayLarge: _baseTextTheme.displayLarge?.copyWith(
      fontSize: 57,
      fontWeight: FontWeight.w400,
      height: 1.12,
      letterSpacing: -0.25,
    ),
    displayMedium: _baseTextTheme.displayMedium?.copyWith(
      fontSize: 45,
      fontWeight: FontWeight.w400,
      height: 1.16,
      letterSpacing: 0,
    ),
    displaySmall: _baseTextTheme.displaySmall?.copyWith(
      fontSize: 36,
      fontWeight: FontWeight.w400,
      height: 1.22,
      letterSpacing: 0,
    ),
  );
  
  // Dark theme typography (same as light with color adjustments)
  static TextTheme get darkTextTheme => lightTextTheme;
}

/// Responsive breakpoints configuration
abstract class AppBreakpoints {
  // Standard Material Design breakpoints with POS-specific adjustments
  static const ScreenBreakpoint mobile = ScreenBreakpoint(
    start: 0,
    end: 600,
    name: MOBILE,
  );
  
  static const ScreenBreakpoint tablet = ScreenBreakpoint(
    start: 600,
    end: 1024,
    name: TABLET,
  );
  
  static const ScreenBreakpoint desktop = ScreenBreakpoint(
    start: 1024,
    end: 1440,
    name: DESKTOP,
  );
  
  static const ScreenBreakpoint largeDesktop = ScreenBreakpoint(
    start: 1440,
    end: double.infinity,
    name: '4K',
  );
  
  // Responsive wrapper configuration
  static ResponsiveBreakpoints get responsiveBreakpoints => ResponsiveBreakpoints.builder(
    breakpoints: [
      mobile,
      tablet,
      desktop,
      largeDesktop,
    ],
  ).copyWith(
    // Default behavior for different screen sizes
    landscapeTablet: tablet,
    portraitTablet: tablet,
  );
}

/// Animation and transition configurations
abstract class AppAnimations {
  // Duration constants
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration standard = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 500);
  static const Duration extraSlow = Duration(milliseconds: 700);
  
  // Curve constants
  static const Curve easeIn = Curves.easeIn;
  static const Curve easeOut = Curves.easeOut;
  static const Curve easeInOut = Curves.easeInOut;
  static const Curve fastOutSlowIn = Curves.fastOutSlowIn;
  static const Curve bounce = Curves.bounceOut;
  static const Curve elastic = Curves.elasticOut;
  
  // Material 3 emphasized curves
  static const Curve emphasized = Curves.easeInOutCubicEmphasized;
  static const Curve emphasizedDecelerate = Curves.easeOutCubic;
  static const Curve emphasizedAccelerate = Curves.easeInCubic;
}

/// Spacing and sizing constants
abstract class AppSpacing {
  // Base spacing unit (8dp grid)
  static const double baseUnit = 8.0;
  
  // Common spacing values
  static const double xs = baseUnit * 0.5; // 4dp
  static const double sm = baseUnit; // 8dp
  static const double md = baseUnit * 2; // 16dp
  static const double lg = baseUnit * 3; // 24dp
  static const double xl = baseUnit * 4; // 32dp
  static const double xxl = baseUnit * 6; // 48dp
  static const double xxxl = baseUnit * 8; // 64dp
  
  // Component specific spacing
  static const double cardPadding = md;
  static const double screenPadding = md;
  static const double sectionSpacing = lg;
  static const double buttonHeight = 56.0;
  static const double minTouchTarget = 48.0;
  
  // Responsive spacing multipliers
  static double getResponsiveSpacing(BuildContext context, double baseSpacing) {
    final breakpoint = ResponsiveBreakpoints.of(context);
    
    if (breakpoint.equals(MOBILE)) {
      return baseSpacing;
    } else if (breakpoint.equals(TABLET)) {
      return baseSpacing * 1.25;
    } else {
      return baseSpacing * 1.5;
    }
  }
}

/// Main theme configuration
class AppTheme {
  // Private constructor
  AppTheme._();
  
  /// Get light theme
  static ThemeData get light => _buildTheme(
    colorScheme: AppColorSchemes.light,
    textTheme: AppTypography.lightTextTheme,
    brightness: Brightness.light,
  );
  
  /// Get dark theme
  static ThemeData get dark => _buildTheme(
    colorScheme: AppColorSchemes.dark,
    textTheme: AppTypography.darkTextTheme,
    brightness: Brightness.dark,
  );
  
  /// Get high contrast light theme
  static ThemeData get lightHighContrast => _buildTheme(
    colorScheme: AppColorSchemes.lightHighContrast,
    textTheme: AppTypography.lightTextTheme,
    brightness: Brightness.light,
    isHighContrast: true,
  );
  
  /// Get high contrast dark theme
  static ThemeData get darkHighContrast => _buildTheme(
    colorScheme: AppColorSchemes.darkHighContrast,
    textTheme: AppTypography.darkTextTheme,
    brightness: Brightness.dark,
    isHighContrast: true,
  );
  
  /// Build theme with common configuration
  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required TextTheme textTheme,
    required Brightness brightness,
    bool isHighContrast = false,
  }) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: textTheme,
      brightness: brightness,
      
      // App Bar Theme
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 1,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: colorScheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: brightness == Brightness.light 
              ? Brightness.dark 
              : Brightness.light,
          statusBarBrightness: brightness,
        ),
      ),
      
      // Bottom Navigation Theme
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        type: BottomNavigationBarType.fixed,
        backgroundColor: colorScheme.surface,
        selectedItemColor: colorScheme.primary,
        unselectedItemColor: colorScheme.onSurfaceVariant,
        selectedLabelStyle: textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w500,
        ),
        unselectedLabelStyle: textTheme.labelSmall,
        elevation: 3,
      ),
      
      // Card Theme
      cardTheme: CardTheme(
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.hardEdge,
        margin: const EdgeInsets.all(AppSpacing.sm),
      ),
      
      // Elevated Button Theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 1,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          minimumSize: const Size(0, AppSpacing.buttonHeight),
        ),
      ),
      
      // Filled Button Theme
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          minimumSize: const Size(0, AppSpacing.buttonHeight),
        ),
      ),
      
      // Text Button Theme
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      
      // Input Decoration Theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceVariant.withOpacity(0.4),
        contentPadding: const EdgeInsets.all(AppSpacing.md),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: colorScheme.outline,
            width: 1,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: colorScheme.outline,
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: colorScheme.primary,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: colorScheme.error,
            width: 2,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: colorScheme.error,
            width: 2,
          ),
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant.withOpacity(0.6),
        ),
        errorStyle: textTheme.bodySmall?.copyWith(
          color: colorScheme.error,
        ),
      ),
      
      // Floating Action Button Theme
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 3,
        highlightElevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      
      // Chip Theme
      chipTheme: ChipThemeData(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        labelStyle: textTheme.labelMedium,
      ),
      
      // Divider Theme
      dividerTheme: DividerThemeData(
        thickness: 1,
        space: 1,
        color: colorScheme.outlineVariant,
      ),
      
      // List Tile Theme
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        titleTextStyle: textTheme.bodyLarge?.copyWith(
          color: colorScheme.onSurface,
        ),
        subtitleTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      
      // Dialog Theme
      dialogTheme: DialogTheme(
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        titleTextStyle: textTheme.headlineSmall?.copyWith(
          color: colorScheme.onSurface,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurface,
        ),
      ),
      
      // Snack Bar Theme
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onInverseSurface,
        ),
      ),
      
      // Switch Theme
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return colorScheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.surfaceVariant;
        }),
      ),
      
      // High contrast adjustments
      visualDensity: isHighContrast 
          ? VisualDensity.compact 
          : VisualDensity.adaptivePlatformDensity,
      
      // Splash and highlight colors
      splashColor: colorScheme.primary.withOpacity(0.12),
      highlightColor: colorScheme.primary.withOpacity(0.08),
      
      // Focus color
      focusColor: colorScheme.primary.withOpacity(0.12),
      
      // Hover color
      hoverColor: colorScheme.onSurface.withOpacity(0.08),
    );
  }
  
  /// Get system brightness
  static Brightness getSystemBrightness() {
    return WidgetsBinding.instance.platformDispatcher.platformBrightness;
  }
  
  /// Check if system is in dark mode
  static bool get isSystemDarkMode => getSystemBrightness() == Brightness.dark;
  
  /// Get responsive text scale factor
  static double getTextScaleFactor(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final breakpoint = ResponsiveBreakpoints.of(context);
    
    // Clamp text scale factor for better readability
    double scaleFactor = mediaQuery.textScaler.scale(1.0).clamp(0.8, 1.3);
    
    // Adjust for larger screens
    if (breakpoint.largerThan(TABLET)) {
      scaleFactor *= 0.95; // Slightly smaller text on larger screens
    }
    
    return scaleFactor;
  }
}

/// Theme mode enum
enum AppThemeMode {
  light,
  dark,
  system,
  lightHighContrast,
  darkHighContrast,
}

/// Theme extension for easy access to custom properties
extension AppThemeExtension on ThemeData {
  /// Get success color (tertiary color in our scheme)
  Color get successColor => colorScheme.tertiary;
  Color get onSuccessColor => colorScheme.onTertiary;
  Color get successContainer => colorScheme.tertiaryContainer;
  Color get onSuccessContainer => colorScheme.onTertiaryContainer;
  
  /// Get warning color (surface variant in our scheme)
  Color get warningColor => colorScheme.surfaceVariant;
  Color get onWarningColor => colorScheme.onSurfaceVariant;
  
  /// Get info color (primary variant)
  Color get infoColor => colorScheme.primaryContainer;
  Color get onInfoColor => colorScheme.onPrimaryContainer;
  
  /// Custom shadows
  List<BoxShadow> get lightShadow => [
    BoxShadow(
      color: colorScheme.shadow.withOpacity(0.08),
      blurRadius: 4,
      offset: const Offset(0, 2),
    ),
  ];
  
  List<BoxShadow> get mediumShadow => [
    BoxShadow(
      color: colorScheme.shadow.withOpacity(0.12),
      blurRadius: 8,
      offset: const Offset(0, 4),
    ),
  ];
  
  List<BoxShadow> get heavyShadow => [
    BoxShadow(
      color: colorScheme.shadow.withOpacity(0.16),
      blurRadius: 16,
      offset: const Offset(0, 8),
    ),
  ];
}