import 'package:foodwise/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeAuthService implements AuthService {
  FakeAuthService({this.onboardingComplete = false, this.loggedIn = false});

  bool onboardingComplete;
  bool loggedIn;
  bool registrationNeedsConfirmation = false;
  String? lastLoginEmail;
  String? lastLoginPassword;
  String? lastRegisteredName;
  String? lastRegisteredPassword;
  String profileName = 'Nama Akun';

  @override
  Stream<AuthState> get authStateChanges => const Stream<AuthState>.empty();

  @override
  bool get hasCurrentSession => loggedIn;

  @override
  bool get hasBindingConflict => false;

  @override
  Future<AppStartDestination> getStartDestination() async {
    if (!onboardingComplete) return AppStartDestination.onboarding;
    return loggedIn ? AppStartDestination.home : AppStartDestination.login;
  }

  @override
  Future<void> completeOnboarding() async {
    onboardingComplete = true;
    await (await SharedPreferences.getInstance()).setBool(
      SupabaseAuthService.onboardingCompleteKey,
      true,
    );
  }

  @override
  Future<RegistrationResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    lastRegisteredName = name;
    lastRegisteredPassword = password;

    if (!registrationNeedsConfirmation) {
      loggedIn = true;
      await InstallAccountBinding().bind('fake-user-id');
    }

    return RegistrationResult(
      requiresEmailConfirmation: registrationNeedsConfirmation,
    );
  }

  @override
  Future<void> login({required String email, required String password}) async {
    lastLoginEmail = email;
    lastLoginPassword = password;
    loggedIn = true;
    await InstallAccountBinding().bind('fake-user-id');
  }

  @override
  Future<void> logout() async {
    loggedIn = false;
  }

  @override
  Future<LocalUserProfile> loadProfile() async =>
      LocalUserProfile(name: profileName, email: 'akun@example.com');

  @override
  Future<LocalUserProfile> updateProfile({
    required String name,
    String? photoPath,
  }) async {
    profileName = name.trim();
    return LocalUserProfile(name: profileName, email: 'akun@example.com');
  }

  @override
  Future<void> requestPasswordReset({required String email}) async {}

  @override
  Future<void> updatePassword({required String password}) async {}

  @override
  Future<bool> ensureCurrentSessionBinding() async => loggedIn;
}
