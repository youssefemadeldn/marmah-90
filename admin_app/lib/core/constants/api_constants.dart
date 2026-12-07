class ApiConstants {
  const ApiConstants._();

  // Pick the environment at build time: --dart-define=ENVIRONMENT=dev|staging|prod (default: dev).
  static const String _environment = String.fromEnvironment('ENVIRONMENT', defaultValue: 'dev');
  static const String _devUrl = String.fromEnvironment('DEV_API_URL', defaultValue: 'http://10.0.2.2:5000/api/v1');
  static const String _stagingUrl = String.fromEnvironment('STAGING_API_URL', defaultValue: 'https://marmah-staging-api.169.58.64.110.sslip.io/api/v1');
  static const String _prodUrl = String.fromEnvironment('PROD_API_URL', defaultValue: 'https://marmah-api.169.58.64.110.sslip.io/api/v1');

  /// The HTTP log is on for dev and staging builds and never for prod, so a
  /// failed call is readable from a release staging build's logcat.
  static bool get httpLogEnabled => _environment == 'dev' || _environment == 'staging';

  static String get baseUrl => switch (_environment) {
        'prod' => _prodUrl,
        'staging' => _stagingUrl,
        _ => _devUrl,
      };

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 20);
  static const Duration sendTimeout = Duration(seconds: 20);

  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String refreshToken = '/auth/refresh';
  static const String logout = '/auth/logout';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';

  static const List<String> publicPaths = [login, register, refreshToken, forgotPassword, resetPassword];
}
