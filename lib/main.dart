import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/category_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/register_screen.dart';
import 'services/expiry_notification_service.dart';
import 'services/auth_service.dart';
import 'services/supabase_config.dart';
import 'screens/food_stock_screen.dart';
import 'screens/food_waste_statistics_screen.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';
import 'screens/scan_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await ExpiryNotificationService.instance.initialize();
  } catch (error, stackTrace) {
    debugPrint('Inisialisasi pengingat kedaluwarsa gagal: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
  final configurationError = SupabaseConfig.validate();
  if (configurationError != null) {
    runApp(FoodWiseApp(startupError: configurationError));
    return;
  }
  try {
    await Supabase.initialize(
      url: SupabaseConfig.projectUrl,
      publishableKey: SupabaseConfig.publishableKey,
    );
    runApp(FoodWiseApp(authService: SupabaseAuthService()));
  } catch (_) {
    runApp(
      FoodWiseApp(
        startupError:
            'Supabase gagal diinisialisasi. Periksa konfigurasi '
            'project dan koneksi, lalu coba lagi.',
      ),
    );
  }
}

class FoodWiseApp extends StatefulWidget {
  const FoodWiseApp({super.key, this.authService, this.startupError});

  final AuthService? authService;
  final String? startupError;

  @override
  State<FoodWiseApp> createState() => _FoodWiseAppState();
}

class _FoodWiseAppState extends State<FoodWiseApp> {
  static const _themePreferenceKey = 'foodwise_theme_mode';
  ThemeMode _themeMode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    _muatTema();
  }

  Future<void> _muatTema() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final savedMode = preferences.getString(_themePreferenceKey);
      final mode = ThemeMode.values.where((value) => value.name == savedMode);
      if (savedMode == null || mode.isEmpty || !mounted) return;
      setState(() => _themeMode = mode.first);
    } catch (error) {
      debugPrint('Preferensi tema FoodWise gagal dimuat: $error');
    }
  }

  Future<void> _ubahTema(ThemeMode mode) async {
    if (_themeMode != mode) setState(() => _themeMode = mode);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_themePreferenceKey, mode.name);
    } catch (error) {
      debugPrint('Preferensi tema FoodWise gagal disimpan: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FoodWise',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,
      builder: (context, child) => AppThemeScope(
        themeMode: _themeMode,
        onThemeModeChanged: _ubahTema,
        child: child ?? const SizedBox.shrink(),
      ),
      home: widget.startupError != null
          ? _StartupErrorScreen(message: widget.startupError!)
          : AppEntryScreen(authService: widget.authService!),
    );
  }
}

enum _EntryStage {
  loading,
  onboarding,
  login,
  register,
  forgotPassword,
  passwordRecovery,
  home,
}

class AppEntryScreen extends StatefulWidget {
  const AppEntryScreen({super.key, required this.authService});

  final AuthService authService;

  @override
  State<AppEntryScreen> createState() => _AppEntryScreenState();
}

class _AppEntryScreenState extends State<AppEntryScreen> {
  _EntryStage _stage = _EntryStage.loading;
  bool _initialCheckComplete = false;
  bool _showBindingMessage = false;
  bool _pendingRecovery = false;
  late final StreamSubscription<AuthState> _authSubscription;
  int _authEventVersion = 0;

  @override
  void initState() {
    super.initState();
    _authSubscription = widget.authService.authStateChanges.listen(
      _handleAuthState,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Listener sesi Supabase gagal: $error');
        debugPrintStack(stackTrace: stackTrace);
        if (mounted) {
          setState(() => _showBindingMessage = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Status sesi belum dapat diperbarui. Periksa koneksi.',
              ),
            ),
          );
        }
      },
    );
    _muatTujuanAwal();
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  Future<void> _handleAuthState(AuthState state) async {
    if (!_initialCheckComplete) {
      if (state.event == AuthChangeEvent.passwordRecovery) {
        _pendingRecovery = true;
      }
      return;
    }
    final eventVersion = ++_authEventVersion;
    if (state.event == AuthChangeEvent.passwordRecovery) {
      _pendingRecovery = false;
      if (mounted) setState(() => _stage = _EntryStage.passwordRecovery);
      return;
    }
    if (state.event == AuthChangeEvent.signedOut) {
      if (mounted && _stage != _EntryStage.onboarding) {
        setState(() {
          _showBindingMessage = widget.authService.hasBindingConflict;
          _stage = _EntryStage.login;
        });
      }
      return;
    }
    if (_stage == _EntryStage.passwordRecovery) return;
    if (state.session == null) return;
    late final bool accepted;
    try {
      accepted = await widget.authService.ensureCurrentSessionBinding();
    } catch (error, stackTrace) {
      debugPrint('Pemeriksaan sesi FoodWise gagal: ${authErrorMessage(error)}');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      if (eventVersion == _authEventVersion &&
          _stage != _EntryStage.onboarding) {
        setState(() {
          _showBindingMessage = widget.authService.hasBindingConflict;
          _stage = _EntryStage.login;
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sesi belum dapat diverifikasi. Masuk kembali setelah memeriksa koneksi.',
          ),
        ),
      );
      return;
    }
    if (!mounted || eventVersion != _authEventVersion) return;
    if (_stage == _EntryStage.onboarding) {
      setState(() => _showBindingMessage = !accepted);
      return;
    }
    setState(() {
      _showBindingMessage = !accepted;
      _stage = accepted ? _EntryStage.home : _EntryStage.login;
    });
  }

  Future<void> _muatTujuanAwal() async {
    late final AppStartDestination destination;
    try {
      destination = await widget.authService.getStartDestination();
    } catch (error, stackTrace) {
      debugPrint('Pemeriksaan sesi awal gagal: ${authErrorMessage(error)}');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _initialCheckComplete = true;
      setState(() {
        _stage = _EntryStage.login;
        _showBindingMessage = widget.authService.hasBindingConflict;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sesi belum dapat diverifikasi. Masuk kembali setelah memeriksa koneksi.',
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    _initialCheckComplete = true;
    setState(() {
      _stage = _pendingRecovery
          ? _EntryStage.passwordRecovery
          : switch (destination) {
              AppStartDestination.onboarding => _EntryStage.onboarding,
              AppStartDestination.login => _EntryStage.login,
              AppStartDestination.home => _EntryStage.home,
            };
      _showBindingMessage =
          destination == AppStartDestination.login &&
          widget.authService.hasBindingConflict;
    });
  }

  Future<void> _selesaiOnboarding() async {
    try {
      await widget.authService.completeOnboarding();
      final destination = await widget.authService.getStartDestination();
      if (mounted) {
        setState(() {
          _stage = destination == AppStartDestination.home
              ? _EntryStage.home
              : _EntryStage.login;
          _showBindingMessage = widget.authService.hasBindingConflict;
        });
      }
    } catch (error, stackTrace) {
      debugPrint(
        'Pemeriksaan sesi setelah onboarding gagal: ${authErrorMessage(error)}',
      );
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _stage = _EntryStage.login;
        _showBindingMessage = widget.authService.hasBindingConflict;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sesi belum dapat diverifikasi. Masuk kembali setelah memeriksa koneksi.',
          ),
        ),
      );
    }
  }

  void _masukBeranda() => setState(() => _stage = _EntryStage.home);

  Future<void> _logout() async {
    setState(() => _stage = _EntryStage.login);
  }

  Future<void> _keluarDariPemulihan() async {
    try {
      await widget.authService.logout();
      if (mounted) setState(() => _stage = _EntryStage.login);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = switch (_stage) {
      _EntryStage.loading => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      _EntryStage.onboarding => OnboardingScreen(
        onCompleted: _selesaiOnboarding,
      ),
      _EntryStage.login => LoginScreen(
        authService: widget.authService,
        onAuthenticated: _masukBeranda,
        showBindingMessage: _showBindingMessage,
        onRegister: () => setState(() => _stage = _EntryStage.register),
        onForgotPassword: () =>
            setState(() => _stage = _EntryStage.forgotPassword),
      ),
      _EntryStage.register => RegisterScreen(
        authService: widget.authService,
        onRegistered: (requiresEmailConfirmation) => setState(
          () => _stage = requiresEmailConfirmation
              ? _EntryStage.login
              : _EntryStage.home,
        ),
        onLogin: () => setState(() => _stage = _EntryStage.login),
      ),
      _EntryStage.forgotPassword => ForgotPasswordScreen(
        authService: widget.authService,
        onBackToLogin: () => setState(() => _stage = _EntryStage.login),
      ),
      _EntryStage.passwordRecovery => ForgotPasswordScreen(
        authService: widget.authService,
        recoveryMode: true,
        onBackToLogin: () => setState(() => _stage = _EntryStage.login),
      ),
      _EntryStage.home => MainNavigationScreen(
        authService: widget.authService,
        onLogout: _logout,
      ),
    };

    return PopScope<Object?>(
      canPop: _stage == _EntryStage.login || _stage == _EntryStage.home,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || !mounted) return;
        if (_stage == _EntryStage.register ||
            _stage == _EntryStage.forgotPassword ||
            _stage == _EntryStage.passwordRecovery) {
          if (_stage == _EntryStage.passwordRecovery) {
            unawaited(_keluarDariPemulihan());
          } else {
            setState(() => _stage = _EntryStage.login);
          }
        }
      },
      child: content,
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 48),
              const SizedBox(height: 16),
              const Text(
                'FoodWise belum dapat terhubung ke Supabase',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    ),
  );
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({
    super.key,
    required this.authService,
    required this.onLogout,
  });

  final AuthService authService;
  final Future<void> Function() onLogout;

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _index = 0;
  bool _stokPerluPerhatian = false;

  void _bukaStok({bool perluPerhatian = false}) {
    setState(() {
      _index = 3;
      _stokPerluPerhatian = perluPerhatian;
    });
  }

  void _pilihTujuan(int index) {
    setState(() {
      _index = index;
      if (index == 3) _stokPerluPerhatian = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;
    final halaman = <Widget>[
      HomeScreen(
        onOpenStock: _bukaStok,
        authService: widget.authService,
        onLogout: widget.onLogout,
      ),
      const CategoryScreen(),
      const ScanScreen(),
      FoodStockScreen(filterPerluPerhatian: _stokPerluPerhatian),
      const FoodWasteStatisticsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: halaman),
      bottomNavigationBar: _bottomNavigationBar(warna),
    );
  }

  Widget _bottomNavigationBar(ColorScheme warna) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: 82 + bottomInset,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: warna.surface,
                border: Border(
                  top: BorderSide(color: warna.outlineVariant, width: 1),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.05),
                    blurRadius: 12,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 82,
            child: Row(
              children: [
                _tujuanNav(
                  0,
                  Icons.home_rounded,
                  Icons.home_outlined,
                  'Beranda',
                ),
                _tujuanNav(
                  1,
                  Icons.grid_view_rounded,
                  Icons.grid_view_outlined,
                  'Kategori',
                ),
                _tombolScanNavigation(),
                _tujuanNav(
                  3,
                  Icons.inventory_2_rounded,
                  Icons.inventory_2_outlined,
                  'Stok',
                ),
                _tujuanNav(
                  4,
                  Icons.bar_chart_rounded,
                  Icons.bar_chart_outlined,
                  'Statistik',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tombolScanNavigation() {
    return Expanded(
      child: Tooltip(
        message: 'Scan',
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _pilihTujuan(2),
          child: SizedBox(
            height: 82,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  top: -23,
                  child: Container(
                    width: 62,
                    height: 62,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      shape: BoxShape.circle,
                    ),
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: AppTheme.greenGradient,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.crop_free_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 49,
                  child: Text(
                    'SCAN',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tujuanNav(
    int index,
    IconData selected,
    IconData unselected,
    String label,
  ) {
    final aktif = _index == index;
    final warna = Theme.of(context).colorScheme;
    final warnaAktif = warna.primary;
    final warnaNonaktif = warna.onSurfaceVariant;

    return Expanded(
      child: InkWell(
        onTap: () => _pilihTujuan(index),
        child: SizedBox(
          height: 82,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                aktif ? selected : unselected,
                color: aktif ? warnaAktif : warnaNonaktif,
                size: 27,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: aktif ? warnaAktif : warnaNonaktif,
                  fontWeight: aktif ? FontWeight.w600 : FontWeight.normal,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: 24,
                height: 3,
                decoration: BoxDecoration(
                  color: aktif ? warnaAktif : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
