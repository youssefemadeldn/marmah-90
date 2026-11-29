import 'package:equatable/equatable.dart';

class AdminUser extends Equatable {
  final String id;
  final String fullName;
  final String email;
  const AdminUser({required this.id, required this.fullName, required this.email});

  @override
  List<Object?> get props => [id, fullName, email];
}
