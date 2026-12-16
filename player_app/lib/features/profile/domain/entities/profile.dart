import 'package:equatable/equatable.dart';

class Profile extends Equatable {
  final String fullName;
  final String phone;
  final String email;
  final String? nickname;
  final String? avatarUrl;
  final String preferredLanguage;
  const Profile({required this.fullName, required this.phone, required this.email, this.nickname, required this.preferredLanguage, this.avatarUrl});

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        fullName: json['fullName'] as String,
        phone: json['phone'] as String,
        email: json['email'] as String,
        nickname: json['nickname'] as String?,
        avatarUrl: json['avatarUrl'] as String?,
        preferredLanguage: (json['preferredLanguage'] as String?) ?? 'en',
      );

  @override
  List<Object?> get props => [fullName, phone, email, nickname, preferredLanguage, avatarUrl];
}
