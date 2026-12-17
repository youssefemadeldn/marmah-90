import 'package:equatable/equatable.dart';

class AppUser extends Equatable {
  final String id;
  final String fullName;
  final String phone;
  final String email;
  final bool isBlocked;
  final int bookingsCount;

  /// The member's picture, when they have one. The API has carried it since the photos work
  /// (`UserProfileDto.AvatarUrl`); the app threw it away until G-MEDIA-04 asked the users list to draw it.
  final String? avatarUrl;

  const AppUser({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.isBlocked,
    required this.bookingsCount,
    this.avatarUrl,
  });

  @override
  List<Object?> get props => [id, fullName, phone, email, isBlocked, bookingsCount, avatarUrl];
}

class UsersPage extends Equatable {
  final List<AppUser> items;
  final bool hasMore;
  const UsersPage(this.items, {required this.hasMore});

  @override
  List<Object?> get props => [items, hasMore];
}
