import 'package:equatable/equatable.dart';

class AppUser extends Equatable {
  final String id;
  final String fullName;
  final String phone;
  final String email;
  final bool isBlocked;
  final int bookingsCount;
  const AppUser({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.isBlocked,
    required this.bookingsCount,
  });

  @override
  List<Object?> get props => [id, fullName, phone, email, isBlocked, bookingsCount];
}

class UsersPage extends Equatable {
  final List<AppUser> items;
  final bool hasMore;
  const UsersPage(this.items, {required this.hasMore});

  @override
  List<Object?> get props => [items, hasMore];
}
