class AppRoutes {
  const AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String home = '/home';

  /// A club's board, inside the shell so the tabs stay. `:id` is the club id.
  static const String clubSlots = '/home/club/:id';
  static const String myBookings = '/my-bookings';
  static const String profile = '/profile';
  static const String notifications = '/notifications';
  static const String privacy = '/privacy';
  static const String hold = '/hold';
  static const String bookingDetails = '/booking/:id';

  static String bookingDetailsPath(String id) => '/booking/$id';

  static String clubSlotsPath(String id) => '/home/club/$id';
}
