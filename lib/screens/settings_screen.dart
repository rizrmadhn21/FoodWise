import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'privacy_screen.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.authService,
    required this.onLogout,
  });

  final AuthService authService;
  final Future<void> Function() onLogout;

  String _labelTema(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Ikuti tema perangkat',
    ThemeMode.light => 'Terang',
    ThemeMode.dark => 'Gelap',
  };

  Future<void> _pilihTema(BuildContext context, AppThemeScope settings) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tampilan'),
        content: RadioGroup<ThemeMode>(
          groupValue: settings.themeMode,
          onChanged: (selectedMode) {
            if (selectedMode == null) return;
            settings.onThemeModeChanged(selectedMode);
            Navigator.pop(dialogContext);
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: ThemeMode.values.map((mode) {
              return RadioListTile<ThemeMode>(
                value: mode,
                title: Text(_labelTema(mode)),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = AppThemeScope.maybeOf(context);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Akun dan aplikasi',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: const Text('Profil'),
                  subtitle: const Text('Lihat informasi akun FoodWise'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfileScreen(
                        authService: authService,
                        onLogout: onLogout,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privasi'),
                  subtitle: const Text('Pelajari penyimpanan data FoodWise'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PrivacyScreen()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.contrast_outlined),
              title: const Text('Tampilan'),
              subtitle: Text(
                _labelTema(themeSettings?.themeMode ?? ThemeMode.system),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: themeSettings == null
                  ? null
                  : () => _pilihTema(context, themeSettings),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(AppTheme.controlRadius),
            ),
            child: Text(
              'Akun menggunakan Supabase Auth. Data stok dan pengingat tetap '
              'disimpan secara lokal dan belum disinkronkan ke cloud.',
              style: TextStyle(color: colors.onPrimaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}
