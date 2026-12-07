import 'package:google_sign_in/google_sign_in.dart';

/// [GoogleSignIn.instance] must be initialized exactly once per app run, and
/// both Drive backup and Game Rooms use it.
class GoogleSignInGate {
  static Future<void>? _init;

  static Future<GoogleSignIn> ready() async {
    final g = GoogleSignIn.instance;
    await (_init ??= g.initialize());
    return g;
  }
}
