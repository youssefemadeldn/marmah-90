import '../../domain/entities/admin_user.dart';

class AuthResponse {
  final String accessToken;
  final String refreshToken;
  final String role;
  final AdminUser user;
  const AuthResponse({required this.accessToken, required this.refreshToken, required this.role, required this.user});

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>;
    return AuthResponse(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      role: user['role'] as String,
      user: AdminUser(id: user['id'] as String, fullName: user['fullName'] as String, email: user['email'] as String),
    );
  }

  bool get isAdmin => role == 'Admin';
}
