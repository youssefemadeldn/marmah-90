import '../../../club/domain/entities/club_summary.dart';
import '../../domain/entities/admin_user.dart';

class AuthResponse {
  final String accessToken;
  final String refreshToken;
  final String role;
  final AdminUser user;

  /// The club a club admin answers for. Null for a player and for a super admin.
  final ClubSummary? club;

  const AuthResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.role,
    required this.user,
    this.club,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>;
    return AuthResponse(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      role: user['role'] as String,
      user: AdminUser(id: user['id'] as String, fullName: user['fullName'] as String, email: user['email'] as String),
      club: json['club'] is Map<String, dynamic>
          ? ClubSummary.fromJson(json['club'] as Map<String, dynamic>)
          : null,
    );
  }

  /// Phase C renamed the role. Anything else signing in here is refused, and the repository says
  /// so with its own code so the screen can explain which app the account belongs to.
  bool get isAdmin => role == 'CLUB_ADMIN';
}
