import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const foodWiseAuthRedirect = 'foodwise://auth-callback';

class LocalUserProfile {
  const LocalUserProfile({
    required this.name,
    required this.email,
    this.avatarUrl,
  });

  final String name;
  final String email;
  final String? avatarUrl;
}

enum AppStartDestination { onboarding, login, home }

class RegistrationResult {
  const RegistrationResult({required this.requiresEmailConfirmation});

  final bool requiresEmailConfirmation;
}

class AccountBindingException implements Exception {
  const AccountBindingException();

  @override
  String toString() =>
      'Instalasi FoodWise ini masih terikat pada akun sebelumnya. '
      'Gunakan akun tersebut untuk melanjutkan.';
}

class ProfileUpdateException implements Exception {
  const ProfileUpdateException(this.message);

  final String message;
}

String authErrorMessage(Object error) {
  if (error is AccountBindingException) return error.toString();
  if (error is ProfileUpdateException) return error.message;
  if (error is AuthRetryableFetchException) {
    return 'Tidak dapat terhubung ke layanan akun. Periksa koneksi internet.';
  }
  if (error is AuthException) {
    final message = error.message.toLowerCase();
    if (message.contains('invalid login credentials') ||
        message.contains('invalid_credentials')) {
      return 'Email atau password tidak cocok.';
    }
    if (message.contains('already registered') ||
        message.contains('user already exists')) {
      return 'Email tersebut sudah terdaftar. Coba masuk atau gunakan email lain.';
    }
    if (message.contains('email not confirmed')) {
      return 'Email belum diverifikasi. Periksa email Anda terlebih dahulu.';
    }
    return 'Layanan akun menolak permintaan. Coba lagi beberapa saat.';
  }
  return 'Terjadi kendala saat menghubungi layanan akun. Coba lagi.';
}

class InstallAccountBinding {
  static const boundUserIdKey = 'foodwise_bound_supabase_uid';

  Future<void> bind(String userId) async {
    final preferences = await SharedPreferences.getInstance();
    final boundUserId = preferences.getString(boundUserIdKey);
    if (boundUserId == null) {
      await preferences.setString(boundUserIdKey, userId);
      return;
    }
    if (boundUserId != userId) throw const AccountBindingException();
  }
}

abstract interface class AuthService {
  Stream<AuthState> get authStateChanges;
  bool get hasCurrentSession;
  bool get hasBindingConflict;
  Future<AppStartDestination> getStartDestination();
  Future<void> completeOnboarding();
  Future<RegistrationResult> register({
    required String name,
    required String email,
    required String password,
  });
  Future<void> login({required String email, required String password});
  Future<void> logout();
  Future<LocalUserProfile> loadProfile();
  Future<LocalUserProfile> updateProfile({
    required String name,
    String? photoPath,
  });
  Future<void> requestPasswordReset({required String email});
  Future<void> updatePassword({required String password});
  Future<bool> ensureCurrentSessionBinding();
}

class SupabaseAuthService implements AuthService {
  SupabaseAuthService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  static const onboardingCompleteKey = 'foodwise_onboarding_complete';
  static const _profileAvatarBucket = 'profile-avatars';
  static const _profileAvatarUrlExpirySeconds = 60 * 60 * 24 * 7;

  final SupabaseClient _client;
  final InstallAccountBinding _accountBinding = InstallAccountBinding();
  bool _hasBindingConflict = false;
  Future<void>? _rejectedSessionSignOut;
  int _authAttemptGeneration = 0;
  int? _rejectedSessionKey;

  @override
  bool get hasCurrentSession => _client.auth.currentSession != null;

  @override
  bool get hasBindingConflict => _hasBindingConflict;

  @override
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  @override
  Future<AppStartDestination> getStartDestination() async {
    final preferences = await SharedPreferences.getInstance();
    if (!(preferences.getBool(onboardingCompleteKey) ?? false)) {
      return AppStartDestination.onboarding;
    }
    return await ensureCurrentSessionBinding()
        ? AppStartDestination.home
        : AppStartDestination.login;
  }

  @override
  Future<void> completeOnboarding() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(onboardingCompleteKey, true);
  }

  @override
  Future<RegistrationResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _authAttemptGeneration++;
    final response = await _client.auth.signUp(
      email: email.trim().toLowerCase(),
      password: password,
      data: {'name': name.trim()},
      emailRedirectTo: foodWiseAuthRedirect,
    );
    if (response.session != null && response.user != null) {
      try {
        await _bindUser(response.user!.id);
      } on AccountBindingException {
        await _signOutRejectedSession();
        rethrow;
      }
      return const RegistrationResult(requiresEmailConfirmation: false);
    }
    return const RegistrationResult(requiresEmailConfirmation: true);
  }

  @override
  Future<void> login({required String email, required String password}) async {
    _authAttemptGeneration++;
    final response = await _client.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
    final user = response.user;
    if (user == null) {
      throw const AuthException('Login tidak menghasilkan sesi.');
    }
    try {
      await _bindUser(user.id);
    } on AccountBindingException {
      await _signOutRejectedSession();
      rethrow;
    }
  }

  Future<void> _bindUser(String userId) async {
    _hasBindingConflict = false;
    try {
      await _accountBinding.bind(userId);
    } on AccountBindingException {
      _hasBindingConflict = true;
      rethrow;
    }
  }

  Future<void> _signOutRejectedSession() async {
    final session = _client.auth.currentSession;
    if (session == null) return;
    final sessionKey = Object.hash(
      _authAttemptGeneration,
      session.user.id,
      session.accessToken.hashCode,
    );
    if (_rejectedSessionKey == sessionKey) {
      final previousSignOut = _rejectedSessionSignOut;
      if (previousSignOut != null) await previousSignOut;
      return;
    }

    final inFlightSignOut = _rejectedSessionSignOut;
    if (inFlightSignOut != null) {
      await inFlightSignOut;
      return _signOutRejectedSession();
    }

    final signOut = _client.auth.signOut();
    _rejectedSessionSignOut = signOut;
    _rejectedSessionKey = sessionKey;
    try {
      await signOut;
    } catch (_) {
      if (_rejectedSessionKey == sessionKey) _rejectedSessionKey = null;
      rethrow;
    } finally {
      if (identical(_rejectedSessionSignOut, signOut)) {
        _rejectedSessionSignOut = null;
      }
    }
  }

  @override
  Future<bool> ensureCurrentSessionBinding() async {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    try {
      await _bindUser(user.id);
      return true;
    } on AccountBindingException {
      _hasBindingConflict = true;
      await _signOutRejectedSession();
      return false;
    } catch (_) {
      // Fail closed if the local UID check itself fails: do not keep an
      // unverified session eligible for Home.
      await _signOutRejectedSession();
      rethrow;
    }
  }

  @override
  Future<void> logout() => _client.auth.signOut();

  @override
  Future<LocalUserProfile> loadProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('Sesi akun tidak tersedia.');
    final email = user.email ?? '';
    final metadataName = user.userMetadata?['name']?.toString().trim();
    final fallbackName = email.contains('@') ? email.split('@').first : email;
    final avatarPath = user.userMetadata?['avatar_path']?.toString().trim();
    String? avatarUrl;

    if (avatarPath != null && avatarPath.isNotEmpty) {
      try {
        avatarUrl = await _client.storage
            .from(_profileAvatarBucket)
            .createSignedUrl(avatarPath, _profileAvatarUrlExpirySeconds);
      } catch (_) {
        // Profile details remain usable if the avatar is temporarily unavailable.
      }
    }

    return LocalUserProfile(
      name: metadataName == null || metadataName.isEmpty
          ? fallbackName
          : metadataName,
      email: email,
      avatarUrl: avatarUrl,
    );
  }

  @override
  Future<LocalUserProfile> updateProfile({
    required String name,
    String? photoPath,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('Sesi akun tidak tersedia.');

    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw const ProfileUpdateException('Nama profil tidak boleh kosong.');
    }
    if (normalizedName.length > 60) {
      throw const ProfileUpdateException('Nama maksimal 60 karakter.');
    }

    final metadata = <String, dynamic>{'name': normalizedName};

    if (photoPath != null) {
      final photoFile = File(photoPath);
      if (!await photoFile.exists()) {
        throw const ProfileUpdateException('Foto profil tidak dapat dibaca.');
      }

      final extension = p.extension(photoPath).toLowerCase();
      final contentType = switch (extension) {
        '.jpg' || '.jpeg' => 'image/jpeg',
        '.png' => 'image/png',
        '.webp' => 'image/webp',
        _ => null,
      };

      if (contentType == null) {
        throw const ProfileUpdateException('Gunakan foto JPG, PNG, atau WEBP.');
      }

      final photoLength = await photoFile.length();
      if (photoLength == 0 || photoLength > 5 * 1024 * 1024) {
        throw const ProfileUpdateException('Ukuran foto maksimal 5 MB.');
      }
      final photoBytes = await photoFile.readAsBytes();

      const avatarPathSuffix = '/avatar';
      final avatarPath = '${user.id}$avatarPathSuffix';
      await _client.storage
          .from(_profileAvatarBucket)
          .uploadBinary(
            avatarPath,
            photoBytes,
            fileOptions: FileOptions(
              cacheControl: '3600',
              contentType: contentType,
              upsert: true,
            ),
          );
      metadata['avatar_path'] = avatarPath;
    }

    await _client.auth.updateUser(UserAttributes(data: metadata));
    return loadProfile();
  }

  @override
  Future<void> requestPasswordReset({required String email}) =>
      _client.auth.resetPasswordForEmail(
        email.trim().toLowerCase(),
        redirectTo: foodWiseAuthRedirect,
      );

  @override
  Future<void> updatePassword({required String password}) async {
    await _client.auth.updateUser(UserAttributes(password: password));
  }
}
