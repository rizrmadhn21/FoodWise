import 'auth_service.dart';

export 'auth_service.dart' show SupabaseAuthService;

@Deprecated('Use SupabaseAuthService through AuthService.')
typedef LocalAuthService = SupabaseAuthService;