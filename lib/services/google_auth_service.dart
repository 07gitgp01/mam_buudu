import 'package:google_sign_in/google_sign_in.dart';

/// Connexion avec Google sur mobile (google_sign_in 7.x).
///
/// L'app obtient un « ID token » Google et l'envoie à l'API (`/api/auth/google`),
/// qui vérifie la signature et lie le compte à l'utilisateur par son e-mail.
///
/// Les Client IDs OAuth sont passés à la compilation (ce ne sont pas des secrets) :
///   flutter run \
///     --dart-define=GOOGLE_SERVER_CLIENT_ID=xxxx.apps.googleusercontent.com \
///     --dart-define=GOOGLE_IOS_CLIENT_ID=yyyy.apps.googleusercontent.com
/// - GOOGLE_SERVER_CLIENT_ID : client « Application Web » (le même que le site).
///   Sur Android, c'est l'audience de l'ID token.
/// - GOOGLE_IOS_CLIENT_ID : client « iOS » (uniquement pour iOS).
/// Sans GOOGLE_SERVER_CLIENT_ID, le bouton Google n'est pas affiché.
class GoogleAuthService {
  GoogleAuthService._();

  static const String _serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  static const String _iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

  static Future<void>? _init;

  static bool get isConfigured => _serverClientId.isNotEmpty;

  static Future<void> _ensureInitialized() {
    return _init ??= GoogleSignIn.instance.initialize(
      clientId: _iosClientId.isEmpty ? null : _iosClientId,
      serverClientId: _serverClientId,
    );
  }

  /// Ouvre le sélecteur de compte Google et renvoie l'ID token,
  /// ou `null` si l'utilisateur a annulé.
  static Future<String?> obtenirIdToken() async {
    await _ensureInitialized();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  /// À appeler à la déconnexion pour que le prochain « Continuer avec Google »
  /// propose à nouveau le choix du compte.
  static Future<void> deconnecter() async {
    if (!isConfigured) return;
    try {
      await _ensureInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {/* sans importance */}
  }
}
