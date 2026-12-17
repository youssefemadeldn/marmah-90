import '../../domain/entities/app_user.dart';

class UserResponse {
  final Map<String, dynamic> json;
  const UserResponse(this.json);

  factory UserResponse.fromJson(Map<String, dynamic> json) => UserResponse(json);

  AppUser toEntity() => AppUser(
        id: json['id'] as String,
        fullName: json['fullName'] as String,
        phone: json['phone'] as String,
        email: json['email'] as String,
        isBlocked: json['isBlocked'] as bool,
        bookingsCount: json['bookingsCount'] as int? ?? 0,
        avatarUrl: json['avatarUrl'] as String?,
      );
}
