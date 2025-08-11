import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:responsive_framework/responsive_framework.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:logger/logger.dart';

import '../../config/routes.dart';
import '../../config/app_theme.dart';

/// Login screen with animations, biometric support, and responsive design
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  // Form and validation
  final GlobalKey<FormBuilderState> _formKey = GlobalKey<FormBuilderState>();
  
  // Animation controllers
  late AnimationController _formController;
  late AnimationController _biometricController;
  late AnimationController _shakeController;
  
  // Animations
  late Animation<double> _formOpacity;
  late Animation<Offset> _formSlide;
  late Animation<double> _biometricScale;
  late Animation<double> _shakeAnimation;
  
  // State variables
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _biometricAvailable = false;
  bool _biometricEnabled = false;
  bool _isOffline = false;
  String? _errorMessage;
  
  // Services
  final LocalAuthentication _localAuth = LocalAuthentication();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final Logger _logger = Logger();
  
  // Focus nodes
  final FocusNode _usernameFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  
  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _checkConnectivity();
    _checkBiometricSupport();
    _loadSavedCredentials();
  }
  
  void _initializeAnimations() {
    // Form animation controller
    _formController = AnimationController(
      duration: AppAnimations.slow,
      vsync: this,
    );
    
    // Biometric animation controller
    _biometricController = AnimationController(
      duration: AppAnimations.standard,
      vsync: this,
    );
    
    // Shake animation controller
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    
    // Form animations
    _formOpacity = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _formController,
      curve: AppAnimations.easeOut,
    ));
    
    _formSlide = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _formController,
      curve: AppAnimations.emphasized,
    ));
    
    // Biometric animation
    _biometricScale = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _biometricController,
      curve: AppAnimations.elastic,
    ));
    
    // Shake animation for errors
    _shakeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _shakeController,
      curve: Curves.elasticIn,
    ));
    
    // Start form animation
    _formController.forward();
  }
  
  Future<void> _checkConnectivity() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    setState(() {
      _isOffline = connectivityResult.contains(ConnectivityResult.none);
    });
  }
  
  Future<void> _checkBiometricSupport() async {
    try {
      final isAvailable = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      final availableBiometrics = await _localAuth.getAvailableBiometrics();
      
      setState(() {
        _biometricAvailable = isAvailable && 
            isDeviceSupported && 
            availableBiometrics.isNotEmpty;
      });
      
      if (_biometricAvailable) {
        _checkBiometricPreference();
        _biometricController.forward();
      }
      
    } catch (e) {
      _logger.w('Biometric check failed: $e');
      setState(() {
        _biometricAvailable = false;
      });
    }
  }
  
  Future<void> _checkBiometricPreference() async {
    try {
      final preference = await _secureStorage.read(key: 'biometric_enabled');
      setState(() {
        _biometricEnabled = preference == 'true';
      });
    } catch (e) {
      _logger.w('Failed to read biometric preference: $e');
    }
  }
  
  Future<void> _loadSavedCredentials() async {
    try {
      final savedUsername = await _secureStorage.read(key: 'saved_username');
      final rememberPreference = await _secureStorage.read(key: 'remember_me');
      
      if (savedUsername != null) {
        _formKey.currentState?.patchValue({
          'username': savedUsername,
        });
        setState(() {
          _rememberMe = rememberPreference == 'true';
        });
      }
    } catch (e) {
      _logger.w('Failed to load saved credentials: $e');
    }
  }
  
  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.saveAndValidate()) {
      _triggerShakeAnimation();
      return;
    }
    
    final formData = _formKey.currentState!.value;
    final username = formData['username'] as String;
    final password = formData['password'] as String;
    
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    
    try {
      // Simulate login process
      await _performLogin(username, password);
      
      // Save credentials if remember me is checked
      if (_rememberMe) {
        await _saveCredentials(username);
      } else {
        await _clearSavedCredentials();
      }
      
      // Navigate to dashboard
      if (mounted) {
        _navigateToNextScreen();
      }
      
    } catch (e) {
      _handleLoginError(e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  Future<void> _performLogin(String username, String password) async {
    // Simulate network delay
    await Future.delayed(const Duration(seconds: 2));
    
    // TODO: Implement actual authentication logic
    if (username.isEmpty || password.isEmpty) {
      throw Exception('Username and password are required');
    }
    
    if (username == 'demo' && password == 'demo123') {
      // Success
      return;
    }
    
    throw Exception('Invalid username or password');
  }
  
  Future<void> _handleBiometricLogin() async {
    if (!_biometricAvailable || !_biometricEnabled) return;
    
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
      
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Please authenticate to access POS Mobile',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      
      if (didAuthenticate) {
        // Load saved credentials for biometric login
        final savedUsername = await _secureStorage.read(key: 'saved_username');
        if (savedUsername != null) {
          // Navigate to dashboard
          _navigateToNextScreen();
        } else {
          _handleLoginError('No saved credentials for biometric login');
        }
      }
      
    } on PlatformException catch (e) {
      _handleLoginError('Biometric authentication failed: ${e.message}');
    } catch (e) {
      _handleLoginError('Authentication error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  void _handleLoginError(String error) {
    setState(() {
      _errorMessage = error;
    });
    _triggerShakeAnimation();
    HapticFeedback.lightImpact();
  }
  
  void _triggerShakeAnimation() {
    _shakeController.reset();
    _shakeController.forward();
  }
  
  void _navigateToNextScreen() {
    HapticFeedback.lightImpact();
    Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
  }
  
  Future<void> _saveCredentials(String username) async {
    try {
      await _secureStorage.write(key: 'saved_username', value: username);
      await _secureStorage.write(key: 'remember_me', value: _rememberMe.toString());
    } catch (e) {
      _logger.w('Failed to save credentials: $e');
    }
  }
  
  Future<void> _clearSavedCredentials() async {
    try {
      await _secureStorage.delete(key: 'saved_username');
      await _secureStorage.write(key: 'remember_me', value: 'false');
    } catch (e) {
      _logger.w('Failed to clear credentials: $e');
    }
  }
  
  @override
  void dispose() {
    _formController.dispose();
    _biometricController.dispose();
    _shakeController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveBreakpoints.of(context);
    final theme = Theme.of(context);
    
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: theme.brightness == Brightness.light
            ? Brightness.dark
            : Brightness.light,
        systemNavigationBarColor: theme.colorScheme.surface,
        systemNavigationBarIconBrightness: theme.brightness == Brightness.light
            ? Brightness.dark
            : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        body: SafeArea(
          child: responsive.isTablet || responsive.isDesktop
              ? _buildTabletLayout(responsive, theme)
              : _buildMobileLayout(responsive, theme),
        ),
      ),
    );
  }
  
  Widget _buildMobileLayout(ResponsiveBreakpoints responsive, ThemeData theme) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.all(AppSpacing.getResponsiveSpacing(context, AppSpacing.lg)),
      child: Column(
        children: [
          SizedBox(height: AppSpacing.getResponsiveSpacing(context, AppSpacing.xl)),
          
          // Logo and title
          _buildHeader(theme, responsive),
          
          SizedBox(height: AppSpacing.getResponsiveSpacing(context, AppSpacing.xxxl)),
          
          // Login form
          _buildLoginForm(theme, responsive),
          
          SizedBox(height: AppSpacing.getResponsiveSpacing(context, AppSpacing.lg)),
          
          // Biometric login
          if (_biometricAvailable) _buildBiometricSection(theme, responsive),
          
          SizedBox(height: AppSpacing.getResponsiveSpacing(context, AppSpacing.lg)),
          
          // Offline indicator
          if (_isOffline) _buildOfflineIndicator(theme),
        ],
      ),
    );
  }
  
  Widget _buildTabletLayout(ResponsiveBreakpoints responsive, ThemeData theme) {
    return Row(
      children: [
        // Left side - branding/illustration
        Expanded(
          flex: 1,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  theme.colorScheme.primary,
                  theme.colorScheme.primary.withOpacity(0.8),
                  theme.colorScheme.secondary,
                ],
              ),
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.point_of_sale,
                    size: 120,
                    color: theme.colorScheme.onPrimary,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'POS Mobile',
                    style: theme.textTheme.headlineLarge?.copyWith(
                      color: theme.colorScheme.onPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Enterprise Point of Sale Solution',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onPrimary.withOpacity(0.9),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
        
        // Right side - login form
        Expanded(
          flex: 1,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.xxxl),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Welcome text
                    Text(
                      'Welcome Back',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Sign in to your account',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    
                    const SizedBox(height: AppSpacing.xxxl),
                    
                    // Login form
                    _buildLoginForm(theme, responsive),
                    
                    const SizedBox(height: AppSpacing.lg),
                    
                    // Biometric section
                    if (_biometricAvailable) _buildBiometricSection(theme, responsive),
                    
                    const SizedBox(height: AppSpacing.lg),
                    
                    // Offline indicator
                    if (_isOffline) _buildOfflineIndicator(theme),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
  
  Widget _buildHeader(ThemeData theme, ResponsiveBreakpoints responsive) {
    return Column(
      children: [
        // Logo
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                theme.colorScheme.primary,
                theme.colorScheme.secondary,
              ],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(
            Icons.point_of_sale,
            size: 40,
            color: theme.colorScheme.onPrimary,
          ),
        )
            .animate()
            .fadeIn(duration: 600.ms)
            .scale(begin: const Offset(0.5, 0.5), duration: 600.ms, curve: Curves.elasticOut),
        
        SizedBox(height: AppSpacing.lg),
        
        // Title
        Text(
          'Welcome Back',
          style: theme.textTheme.headlineMedium?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        )
            .animate()
            .fadeIn(delay: 200.ms, duration: 600.ms)
            .moveY(begin: 30, duration: 600.ms),
        
        SizedBox(height: AppSpacing.sm),
        
        Text(
          'Sign in to your account',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        )
            .animate()
            .fadeIn(delay: 400.ms, duration: 600.ms)
            .moveY(begin: 30, duration: 600.ms),
      ],
    );
  }
  
  Widget _buildLoginForm(ThemeData theme, ResponsiveBreakpoints responsive) {
    return AnimatedBuilder(
      animation: _formController,
      child: AnimatedBuilder(
        animation: _shakeAnimation,
        child: FormBuilder(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Error message
              if (_errorMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: theme.colorScheme.onErrorContainer,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              
              // Username field
              FormBuilderTextField(
                name: 'username',
                focusNode: _usernameFocus,
                decoration: const InputDecoration(
                  labelText: 'Username',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: FormBuilderValidators.compose([
                  FormBuilderValidators.required(),
                  FormBuilderValidators.minLength(3),
                ]),
                textInputAction: TextInputAction.next,
                onSubmitted: (_) => _passwordFocus.requestFocus(),
              ),
              
              SizedBox(height: AppSpacing.md),
              
              // Password field
              FormBuilderTextField(
                name: 'password',
                focusNode: _passwordFocus,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                ),
                obscureText: _obscurePassword,
                validator: FormBuilderValidators.compose([
                  FormBuilderValidators.required(),
                  FormBuilderValidators.minLength(6),
                ]),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _handleLogin(),
              ),
              
              SizedBox(height: AppSpacing.md),
              
              // Remember me checkbox
              FormBuilderCheckbox(
                name: 'remember_me',
                title: Text(
                  'Remember me',
                  style: theme.textTheme.bodyMedium,
                ),
                initialValue: _rememberMe,
                onChanged: (value) {
                  setState(() {
                    _rememberMe = value ?? false;
                  });
                },
              ),
              
              SizedBox(height: AppSpacing.lg),
              
              // Login button
              SizedBox(
                height: AppSpacing.buttonHeight,
                child: FilledButton(
                  onPressed: _isLoading ? null : _handleLogin,
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Sign In'),
                ),
              ),
              
              SizedBox(height: AppSpacing.md),
              
              // Forgot password
              TextButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Forgot password functionality coming soon'),
                    ),
                  );
                },
                child: const Text('Forgot Password?'),
              ),
            ],
          ),
        ),
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(
              math.sin(_shakeAnimation.value * math.pi * 2) * 4,
              0,
            ),
            child: child,
          );
        },
      ),
      builder: (context, child) {
        return SlideTransition(
          position: _formSlide,
          child: FadeTransition(
            opacity: _formOpacity,
            child: child,
          ),
        );
      },
    );
  }
  
  Widget _buildBiometricSection(ThemeData theme, ResponsiveBreakpoints responsive) {
    return AnimatedBuilder(
      animation: _biometricController,
      child: Column(
        children: [
          // Divider
          Row(
            children: [
              Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Text(
                  'Or',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
            ],
          ),
          
          SizedBox(height: AppSpacing.lg),
          
          // Biometric toggle
          SwitchListTile(
            title: const Text('Enable Biometric Login'),
            subtitle: const Text('Use fingerprint or face recognition'),
            value: _biometricEnabled,
            onChanged: _isLoading
                ? null
                : (value) async {
                    await _secureStorage.write(
                      key: 'biometric_enabled',
                      value: value.toString(),
                    );
                    setState(() {
                      _biometricEnabled = value;
                    });
                  },
          ),
          
          SizedBox(height: AppSpacing.md),
          
          // Biometric login button
          if (_biometricEnabled)
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _handleBiometricLogin,
              icon: const Icon(Icons.fingerprint),
              label: const Text('Sign In with Biometrics'),
            ),
        ],
      ),
      builder: (context, child) {
        return Transform.scale(
          scale: _biometricScale.value,
          child: Opacity(
            opacity: _biometricScale.value,
            child: child,
          ),
        );
      },
    );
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
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.wifi_off,
            size: 16,
            color: theme.onWarningColor,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            'Working Offline',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.onWarningColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 800.ms);
  }
}