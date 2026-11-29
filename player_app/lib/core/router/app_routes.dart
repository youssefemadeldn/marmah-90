class AppRoutes {
  const AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String home = '/home';
  static const String myBookings = '/my-bookings';
  static const String profile = '/profile';
  static const String notifications = '/notifications';
  static const String privacy = '/privacy';
  static const String hold = '/hold';
  static const String bookingDetails = '/booking/:id';

  static String bookingDetailsPath(String id) => '/booking/$id';
}
