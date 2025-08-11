import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:responsive_framework/responsive_framework.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/routes.dart';
import '../../config/app_theme.dart';
import '../../core/services/service_locator.dart';
import '../../core/services/auth_service.dart';
import '../../data/models/user.dart';
import '../widgets/common/loading_overlay.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late final AnimationController _animationController;
  late final AuthService _authService;
  User? _currentUser;
  bool _isLoading = false;
  int? _selectedMenuIndex;

  final List<MenuItem> _menuItems = [
    MenuItem(
      title: 'Audit Count',
      subtitle: 'Stock counting & inventory',
      icon: Icons.inventory_2_outlined,
      route: AppRoutes.auditCount,
      color: Colors.blue,
      isEnabled: true,
    ),
    MenuItem(
      title: 'Purchase Bill',
      subtitle: 'Record purchases',
      icon: Icons.shopping_cart_outlined,
      route: AppRoutes.purchaseBill,
      color: Colors.green,
      isEnabled: true,
    ),
    MenuItem(
      title: 'Sales',
      subtitle: 'Coming soon',
      icon: Icons.point_of_sale_outlined,
      route: null,
      color: Colors.orange,
      isEnabled: false,
    ),
    MenuItem(
      title: 'Reports',
      subtitle: 'View analytics',
      icon: Icons.analytics_outlined,
      route: AppRoutes.reports,
      color: Colors.purple,
      isEnabled: true,
    ),
    MenuItem(
      title: 'Products',
      subtitle: 'Manage inventory',
      icon: Icons.category_outlined,
      route: AppRoutes.products,
      color: Colors.teal,
      isEnabled: true,
    ),
    MenuItem(
      title: 'Settings',
      subtitle: 'App configuration',
      icon: Icons.settings_outlined,
      route: AppRoutes.settings,
      color: Colors.grey,
      isEnabled: true,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _authService = serviceLocator.get<AuthService>();
    _loadUserData();
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    try {
      final user = await _authService.getCurrentUser();
      if (mounted) {
        setState(() {
          _currentUser = user;
        });
      }
    } catch (e) {
      // User data might not be available
    }
  }

  Future<void> _handleLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      setState(() => _isLoading = true);
      try {
        await _authService.logout();
        if (mounted) {
          Navigator.of(context).pushReplacementNamed(AppRoutes.login);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Logout failed: $e')),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  void _handleMenuTap(MenuItem item, int index) {
    if (!item.isEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This feature is coming soon!')),
      );
      return;
    }

    setState(() => _selectedMenuIndex = index);
    HapticFeedback.lightImpact();

    if (item.route != null) {
      Future.delayed(const Duration(milliseconds: 200), () {
        Navigator.of(context).pushNamed(item.route!);
        if (mounted) {
          setState(() => _selectedMenuIndex = null);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTablet = ResponsiveBreakpoints.of(context).largerThan(MOBILE);
    final isDarkMode = theme.brightness == Brightness.dark;

    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: CustomScrollView(
          slivers: [
            _buildAppBar(theme, isDarkMode),
            _buildUserInfo(theme),
            _buildSyncStatus(theme),
            _buildMenuGrid(theme, isTablet),
            _buildQuickActions(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(ThemeData theme, bool isDarkMode) {
    return SliverAppBar(
      expandedHeight: 120,
      floating: true,
      pinned: true,
      elevation: 0,
      backgroundColor: theme.colorScheme.surface,
      flexibleSpace: FlexibleSpaceBar(
        title: Text(
          'POS Mobile',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onSurface,
          ),
        ),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                theme.colorScheme.primary.withOpacity(0.1),
                theme.colorScheme.secondary.withOpacity(0.05),
              ],
            ),
          ),
        ),
      ),
      actions: [
        IconButton(
          icon: Icon(
            isDarkMode ? Icons.light_mode : Icons.dark_mode,
            color: theme.colorScheme.onSurface,
          ),
          onPressed: () {
            // TODO: Implement theme toggle
            HapticFeedback.lightImpact();
          },
        ),
        IconButton(
          icon: Icon(
            Icons.notifications_outlined,
            color: theme.colorScheme.onSurface,
          ),
          onPressed: () {
            HapticFeedback.lightImpact();
            // TODO: Navigate to notifications
          },
        ),
        IconButton(
          icon: Icon(
            Icons.logout,
            color: theme.colorScheme.onSurface,
          ),
          onPressed: _handleLogout,
        ),
      ],
    );
  }

  Widget _buildUserInfo(ThemeData theme) {
    return SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.all(16),
        child: Card(
          elevation: 0,
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: theme.colorScheme.primary,
                  child: Text(
                    _currentUser?.username.substring(0, 2).toUpperCase() ?? 'US',
                    style: TextStyle(
                      color: theme.colorScheme.onPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome back,',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer.withOpacity(0.7),
                        ),
                      ),
                      Text(
                        _currentUser?.fullName ?? 'User',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _currentUser?.role.displayName ?? 'Staff',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_user,
                        size: 16,
                        color: theme.colorScheme.onPrimary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Licensed',
                        style: TextStyle(
                          color: theme.colorScheme.onPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ).animate().fadeIn().slideX(begin: -0.1, end: 0),
    );
  }

  Widget _buildSyncStatus(ThemeData theme) {
    return SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Card(
          elevation: 0,
          color: theme.colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                  ),
                ).animate(onPlay: (controller) => controller.repeat())
                  .shimmer(duration: 2.seconds),
                const SizedBox(width: 12),
                Text(
                  'Connected',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Text(
                  'Last sync: 2 min ago',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSecondaryContainer.withOpacity(0.7),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.sync,
                  size: 16,
                  color: theme.colorScheme.onSecondaryContainer.withOpacity(0.7),
                ),
              ],
            ),
          ),
        ),
      ).animate().fadeIn(delay: 100.ms).slideX(begin: 0.1, end: 0),
    );
  }

  Widget _buildMenuGrid(ThemeData theme, bool isTablet) {
    final crossAxisCount = isTablet ? 3 : 2;
    final childAspectRatio = isTablet ? 1.3 : 1.1;

    return SliverPadding(
      padding: const EdgeInsets.all(16),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: childAspectRatio,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = _menuItems[index];
            final isSelected = _selectedMenuIndex == index;
            
            return _MenuCard(
              item: item,
              isSelected: isSelected,
              onTap: () => _handleMenuTap(item, index),
            ).animate()
              .fadeIn(delay: Duration(milliseconds: 100 + (index * 50)))
              .scale(begin: const Offset(0.8, 0.8), end: const Offset(1, 1));
          },
          childCount: _menuItems.length,
        ),
      ),
    );
  }

  Widget _buildQuickActions(ThemeData theme) {
    return SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quick Actions',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _QuickActionButton(
                    icon: Icons.qr_code_scanner,
                    label: 'Scan',
                    color: theme.colorScheme.primary,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      // TODO: Open barcode scanner
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickActionButton(
                    icon: Icons.search,
                    label: 'Search',
                    color: theme.colorScheme.secondary,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      // TODO: Open product search
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickActionButton(
                    icon: Icons.add_box,
                    label: 'Add',
                    color: theme.colorScheme.tertiary,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      // TODO: Add new product
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1, end: 0),
    );
  }
}

class MenuItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final String? route;
  final Color color;
  final bool isEnabled;

  MenuItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.route,
    required this.color,
    required this.isEnabled,
  });
}

class _MenuCard extends StatelessWidget {
  final MenuItem item;
  final bool isSelected;
  final VoidCallback onTap;

  const _MenuCard({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: isSelected
                ? item.color.withOpacity(0.2)
                : theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? item.color
                  : theme.dividerColor.withOpacity(0.2),
              width: isSelected ? 2 : 1,
            ),
            boxShadow: [
              if (isSelected)
                BoxShadow(
                  color: item.color.withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: item.color.withOpacity(isDarkMode ? 0.3 : 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item.icon,
                        size: 32,
                        color: item.color,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      item.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: item.isEnabled
                            ? theme.colorScheme.onSurface
                            : theme.colorScheme.onSurface.withOpacity(0.5),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withOpacity(0.6),
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (!item.isEnabled)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Soon',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Material(
      color: color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 4),
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}