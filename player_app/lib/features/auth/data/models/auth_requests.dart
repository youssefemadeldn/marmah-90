class LoginRequest {
  final String email;
  final String password;
  const LoginRequest({required this.email, required this.password});

  Map<String, dynamic> toJson() => {'email': email, 'password': password};
}

class RegisterRequest {
  final String fullName;
  final String nickname;
  final String phone;
  final String email;
  final String password;
  final String language;
  const RegisterRequest({
    required this.fullName,
    required this.nickname,
    required this.phone,
    required this.email,
    required this.password,
    required this.language,
  });

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'nickname': nickname,
        'phone': phone,
        'email': email,
        'password': password,
        'preferredLanguage': language == 'ar' ? 'Ar' : 'En',
      };
}
