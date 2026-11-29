class AuthResponse {
  final String accessToken;
  final String refreshToken;
  const AuthResponse({required this.accessToken, required this.refreshToken});

  factory AuthResponse.fromJson(Map<String, dynamic> json) =>
      AuthResponse(accessToken: json['accessToken'] as String, refreshToken: json['refreshToken'] as String);
}
