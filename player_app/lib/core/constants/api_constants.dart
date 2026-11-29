class ApiConstants {
  const ApiConstants._();

  static const String _environment = String.fromEnvironment('ENVIRONMENT', defaultValue: 'dev');
  static const String _devUrl = String.fromEnvironment('DEV_API_URL', defaultValue: 'http://10.0.2.2:5000/api/v1');
  static const String _prodUrl = String.fromEnvironment('PROD_API_URL', defaultValue: 'https://api.marmah90.example/api/v1');

  static String get baseUrl => _environment == 'prod' ? _prodUrl : _devUrl;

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
