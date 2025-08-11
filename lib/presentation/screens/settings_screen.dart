import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/services/mock_service_locator.dart';
import '../../core/mocks/demo_data.dart';
import '../widgets/common/loading_overlay.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isLoading = false;
  Map<String, dynamic>? _systemHealth;
  Map<String, dynamic>? _demoModeInfo;

  @override
  void initState() {
    super.initState();
    _loadSystemInfo();
  }

  Future<void> _loadSystemInfo() async {
    setState(() => _isLoading = true);
    
    try {
      final health = await MockServiceLocator.instance.getMockSystemHealth();
      final demoInfo = MockServiceLocator.instance.demoModeInfo;
      
      setState(() {
        _systemHealth = health;
        _demoModeInfo = demoInfo;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading system info: $e')),
        );
      }
    }
  }

  void _showDemoModeInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Demo Mode Information'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This app is running in DEMO MODE with mock data.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              const Text('Demo Credentials:'),
              const SizedBox(height: 8),
              _buildInfoRow('Users', 'admin, manager, cashier, auditor'),
              _buildInfoRow('Passwords', 'demo, password, 123456, or username'),
              const SizedBox(height: 16),
              const Text('Features:'),
              const SizedBox(height: 8),
              ...(_demoModeInfo?['features'] as List<dynamic>? ?? []).map(
                (feature) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      const Icon(Icons.check, size: 16, color: Colors.green),
                      const SizedBox(width: 8),
                      Expanded(child: Text(feature.toString())),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showSystemHealthDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('System Health'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHealthStatus('Overall Status', _systemHealth?['isHealthy'] == true),
              const SizedBox(height: 16),
              const Text('Mock Services:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...(_systemHealth?['mockServices'] as Map<String, dynamic>? ?? {}).entries.map(
                (entry) => _buildHealthStatus(entry.key, entry.value as bool),
              ),
              const SizedBox(height: 16),
              Text(
                'Last Updated: ${_systemHealth?['timestamp'] ?? 'Unknown'}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildHealthStatus(String service, bool isHealthy) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            isHealthy ? Icons.check_circle : Icons.error,
            size: 16,
            color: isHealthy ? Colors.green : Colors.red,
          ),
          const SizedBox(width: 8),
          Text(service),
          const Spacer(),
          Text(
            isHealthy ? 'Healthy' : 'Error',
            style: TextStyle(
              color: isHealthy ? Colors.green : Colors.red,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Settings'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadSystemInfo,
              tooltip: 'Refresh',
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Demo Mode Banner
            Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.science,
                          color: theme.colorScheme.onPrimaryContainer,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Demo Mode Active',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: theme.colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Using mock data for demonstration',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onPrimaryContainer.withOpacity(0.8),
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _showDemoModeInfo,
                          icon: const Icon(Icons.info),
                          label: const Text('Info'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ).animate().fadeIn().slideY(begin: -0.1),
            
            const SizedBox(height: 24),
            
            // General Settings
            _SettingsSection(
              title: 'General',
              children: [
                _SettingsTile(
                  icon: Icons.person,
                  title: 'User Profile',
                  subtitle: 'View and edit profile information',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Profile settings coming soon!')),
                    );
                  },
                ),
                _SettingsTile(
                  icon: Icons.palette,
                  title: 'Theme',
                  subtitle: 'Light, Dark, or System theme',
                  onTap: () {
                    _showThemeDialog();
                  },
                ),
                _SettingsTile(
                  icon: Icons.language,
                  title: 'Language',
                  subtitle: 'Select app language',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Language settings coming soon!')),
                    );
                  },
                ),
              ],
            ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.1),
            
            const SizedBox(height: 24),
            
            // System Settings
            _SettingsSection(
              title: 'System',
              children: [
                _SettingsTile(
                  icon: Icons.health_and_safety,
                  title: 'System Health',
                  subtitle: 'View system status and diagnostics',
                  onTap: _showSystemHealthDialog,
                ),
                _SettingsTile(
                  icon: Icons.storage,
                  title: 'Database',
                  subtitle: 'Mock database (demo mode)',
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Connected',
                      style: TextStyle(
                        color: Colors.green,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Database is running in mock mode')),
                    );
                  },
                ),
                _SettingsTile(
                  icon: Icons.sync,
                  title: 'Sync Status',
                  subtitle: 'Mock sync (demo mode)',
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Up to date',
                      style: TextStyle(
                        color: Colors.blue,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Sync is simulated in demo mode')),
                    );
                  },
                ),
              ],
            ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),
            
            const SizedBox(height: 24),
            
            // Device Settings
            _SettingsSection(
              title: 'Device',
              children: [
                _SettingsTile(
                  icon: Icons.fingerprint,
                  title: 'Biometric Authentication',
                  subtitle: 'Use fingerprint or face recognition',
                  onTap: () {
                    _showBiometricDialog();
                  },
                ),
                _SettingsTile(
                  icon: Icons.security,
                  title: 'Security',
                  subtitle: 'Password and security settings',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Security settings coming soon!')),
                    );
                  },
                ),
                _SettingsTile(
                  icon: Icons.notifications,
                  title: 'Notifications',
                  subtitle: 'Manage app notifications',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Notification settings coming soon!')),
                    );
                  },
                ),
              ],
            ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1),
            
            const SizedBox(height: 24),
            
            // Data & Privacy
            _SettingsSection(
              title: 'Data & Privacy',
              children: [
                _SettingsTile(
                  icon: Icons.backup,
                  title: 'Data Backup',
                  subtitle: 'Backup app data (demo mode)',
                  onTap: () {
                    _showBackupDialog();
                  },
                ),
                _SettingsTile(
                  icon: Icons.delete,
                  title: 'Clear Demo Data',
                  subtitle: 'Reset all mock data to defaults',
                  onTap: () {
                    _showClearDataDialog();
                  },
                ),
                _SettingsTile(
                  icon: Icons.privacy_tip,
                  title: 'Privacy Policy',
                  subtitle: 'Read our privacy policy',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Privacy policy coming soon!')),
                    );
                  },
                ),
              ],
            ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.1),
            
            const SizedBox(height: 24),
            
            // About
            _SettingsSection(
              title: 'About',
              children: [
                _SettingsTile(
                  icon: Icons.info,
                  title: 'App Version',
                  subtitle: '1.0.0 (Demo)',
                  onTap: () {
                    _showAboutDialog();
                  },
                ),
                _SettingsTile(
                  icon: Icons.help,
                  title: 'Help & Support',
                  subtitle: 'Get help and contact support',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Help & support coming soon!')),
                    );
                  },
                ),
              ],
            ).animate().fadeIn(delay: 500.ms).slideY(begin: 0.1),
            
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  void _showThemeDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Theme'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<String>(
              title: const Text('Light'),
              value: 'light',
              groupValue: 'system',
              onChanged: (value) {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Theme feature coming soon!')),
                );
              },
            ),
            RadioListTile<String>(
              title: const Text('Dark'),
              value: 'dark',
              groupValue: 'system',
              onChanged: (value) {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Theme feature coming soon!')),
                );
              },
            ),
            RadioListTile<String>(
              title: const Text('System'),
              value: 'system',
              groupValue: 'system',
              onChanged: (value) {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Theme feature coming soon!')),
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showBiometricDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Biometric Authentication'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Enable biometric authentication for faster login.'),
            SizedBox(height: 16),
            Text('Available methods:'),
            SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.fingerprint, size: 20, color: Colors.green),
                SizedBox(width: 8),
                Text('Fingerprint (Simulated)'),
              ],
            ),
            SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.face, size: 20, color: Colors.green),
                SizedBox(width: 8),
                Text('Face Recognition (Simulated)'),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Biometric authentication enabled (demo)'),
                  backgroundColor: Colors.green,
                ),
              );
              HapticFeedback.lightImpact();
            },
            child: const Text('Enable'),
          ),
        ],
      ),
    );
  }

  void _showBackupDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Data Backup'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('In demo mode, backup will simulate the process.'),
            SizedBox(height: 16),
            Text('Backup includes:'),
            SizedBox(height: 8),
            Text('• Product data'),
            Text('• Inventory counts'),
            Text('• Purchase bills'),
            Text('• User preferences'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(context).pop();
              
              // Simulate backup process
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Creating backup...')),
              );
              
              await Future.delayed(const Duration(seconds: 2));
              
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Backup completed successfully (demo)'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('Backup Now'),
          ),
        ],
      ),
    );
  }

  void _showClearDataDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Demo Data'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This will reset all mock data to default values.',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            SizedBox(height: 16),
            Text('This action will:'),
            SizedBox(height: 8),
            Text('• Reset product inventory'),
            Text('• Clear audit counts'),
            Text('• Reset purchase bills'),
            Text('• Clear user activities'),
            SizedBox(height: 16),
            Text(
              'This action cannot be undone in demo mode.',
              style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Demo data cleared and reset'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Clear Data'),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (context) => AboutDialog(
        applicationName: 'POS Mobile',
        applicationVersion: '1.0.0 (Demo)',
        applicationIcon: const Icon(Icons.point_of_sale, size: 48),
        children: const [
          Text('A modern point-of-sale application for mobile devices.'),
          SizedBox(height: 16),
          Text('Currently running in demo mode with mock data.'),
          SizedBox(height: 16),
          Text('Features:'),
          Text('• Inventory management'),
          Text('• Audit counting'),
          Text('• Purchase recording'),
          Text('• Sales reporting'),
          Text('• User management'),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SettingsSection({
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 8),
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: trailing ?? const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}