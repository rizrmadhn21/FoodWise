import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodwise/main.dart';
import 'package:foodwise/screens/login_screen.dart';
import 'package:foodwise/screens/profile_screen.dart';
import 'package:foodwise/screens/register_screen.dart';
import 'package:foodwise/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'test_auth_service.dart';

void main() {
  late FakeAuthService authService;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    authService = FakeAuthService();
  });

  test('tujuan awal, onboarding, sesi, dan logout tersimpan lokal', () async {
    expect(await authService.getStartDestination(), AppStartDestination.onboarding);
    await authService.completeOnboarding();
    expect(await authService.getStartDestination(), AppStartDestination.login);
    await authService.login(email: 'demo@example.com', password: 'password123');
    expect(await authService.getStartDestination(), AppStartDestination.home);

    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getKeys().where((key) => key.toLowerCase().contains('password')),
      isEmpty,
    );

    await authService.logout();
    expect(await authService.getStartDestination(), AppStartDestination.login);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        SupabaseAuthService.onboardingCompleteKey,
      ),
      isTrue,
    );
  });

  test('binding UID instalasi bertahan setelah logout dan menolak UID lain', () async {
    final binding = InstallAccountBinding();
    await binding.bind('uid-first');
    await authService.logout();

    await expectLater(binding.bind('uid-second'), throwsA(isA<AccountBindingException>()));
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString(InstallAccountBinding.boundUserIdKey),
      'uid-first',
    );
  });

  testWidgets('pemakaian pertama melewati onboarding sebelum login', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: AppEntryScreen(authService: authService)));
    await tester.pumpAndSettle();
    expect(find.text('Stok makanan lebih teratur'), findsOneWidget);
    expect(find.text('Lewati'), findsNothing);
    expect(find.byType(PageView), findsOneWidget);

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Pantau tanggal kedaluwarsa'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Kurangi makanan terbuang'), findsOneWidget);
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();
    expect(find.text('Selamat datang kembali'), findsOneWidget);
    expect(await authService.getStartDestination(), AppStartDestination.login);
  });

  testWidgets('Back Android dari register kembali ke login', (tester) async {
    await authService.completeOnboarding();
    await tester.pumpWidget(MaterialApp(home: AppEntryScreen(authService: authService)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Buat akun'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Selamat datang kembali'), findsOneWidget);
    expect(find.text('Buat akun'), findsNothing);
    expect(find.text('FoodWise'), findsNothing);
  });

  testWidgets('Back Android dari lupa password kembali ke login', (tester) async {
    await authService.completeOnboarding();
    await tester.pumpWidget(MaterialApp(home: AppEntryScreen(authService: authService)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lupa Password?'));
    await tester.pumpAndSettle();
    expect(find.text('Lupa password'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Selamat datang kembali'), findsOneWidget);
    expect(find.text('Lupa password'), findsNothing);
    expect(find.text('FoodWise'), findsNothing);
  });

  testWidgets('Back Android dari login tidak membuka beranda', (tester) async {
    await authService.completeOnboarding();
    await tester.pumpWidget(MaterialApp(home: AppEntryScreen(authService: authService)));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Selamat datang kembali'), findsOneWidget);
    expect(find.text('Ringkasan Stok'), findsNothing);
  });

  testWidgets('login meneruskan email dan password ke auth service', (
    WidgetTester tester,
  ) async {
    var authenticated = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: authService,
          onAuthenticated: () => authenticated = true,
          onRegister: () {},
          onForgotPassword: () {},
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'demo@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(authenticated, isTrue);
    expect(authService.lastLoginEmail, 'demo@example.com');
    expect(authService.lastLoginPassword, 'password123');
  });

  testWidgets('register meneruskan password dan metadata nama ke service', (
    WidgetTester tester,
  ) async {
    authService.onboardingComplete = true;
    var registered = false;
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterScreen(
          authService: authService,
          onRegistered: (requiresConfirmation) => registered = !requiresConfirmation,
          onLogin: () {},
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'Rizky FoodWise');
    await tester.enterText(find.byType(TextFormField).at(1), 'rizky@example.com');
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.enterText(find.byType(TextFormField).at(3), 'password123');
    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();
    expect(registered, isTrue);
    expect(authService.lastRegisteredName, 'Rizky FoodWise');
    expect(authService.lastRegisteredPassword, 'password123');
    expect(await authService.getStartDestination(), AppStartDestination.home);
  });

  testWidgets('registrasi tanpa sesi meminta verifikasi lalu tetap di login', (
    WidgetTester tester,
  ) async {
    authService.onboardingComplete = true;
    authService.registrationNeedsConfirmation = true;
    var requiresConfirmation = false;
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterScreen(
          authService: authService,
          onRegistered: (required) => requiresConfirmation = required,
          onLogin: () {},
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'Nama User');
    await tester.enterText(find.byType(TextFormField).at(1), 'user@example.com');
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.enterText(find.byType(TextFormField).at(3), 'password123');
    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Periksa email Anda'), findsOneWidget);
    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();
    expect(requiresConfirmation, isTrue);
    expect(await authService.getStartDestination(), AppStartDestination.login);
  });

  testWidgets('logout meminta konfirmasi dan mempertahankan binding lokal', (
    WidgetTester tester,
  ) async {
    authService.onboardingComplete = true;
    await authService.register(
      name: 'Nama Akun',
      email: 'akun@example.com',
      password: 'password123',
    );
    var logoutCallbackCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileScreen(
          authService: authService,
          onLogout: () async => logoutCallbackCalled = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Keluar dari akun?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Keluar'));
    await tester.pumpAndSettle();
    expect(logoutCallbackCalled, isTrue);
    expect(await authService.getStartDestination(), AppStartDestination.login);
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString(InstallAccountBinding.boundUserIdKey),
      isNotNull,
    );
  });
}

