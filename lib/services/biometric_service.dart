import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

/// Résultat de [BiometricService.seConnecter].
enum ConnexionEmpreinte {
  /// Session ouverte.
  ok,

  /// Empreinte refusée, annulée ou non reconnue : on peut réessayer.
  refusee,

  /// Le serveur n'accepte plus la session : il faut le mot de passe.
  expiree,
}

/// Connexion par empreinte.
///
/// Quand elle est activée, une copie de la session est gardée dans le stockage
/// chiffré du téléphone. Elle survit à la déconnexion : la page de connexion
/// peut donc proposer l'empreinte au lieu du mot de passe.
class BiometricService {
  static final LocalAuthentication _auth = LocalAuthentication();
  static const _coffre = FlutterSecureStorage();
  static const _enabledKey = 'biometric_enabled';
  static const _sessionKey = 'biometric_session';

  /// Vérifie si le matériel supporte la biométrie
  static Future<bool> isAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      return canCheck || isSupported;
    } catch (_) {
      return false;
    }
  }

  /// L'utilisateur a-t-il activé la connexion biométrique sur cet appareil ?
  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? false;
  }

  /// Active ou désactive la connexion biométrique
  static Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, enabled);
    if (enabled) {
      await memoriserSession();
    } else {
      await _oublierSession();
    }
  }

  /// Lance la prompt biométrique. Retourne true si succès.
  static Future<bool> authenticate({String reason = 'Déverrouillez pour continuer'}) async {
    try {
      final available = await isAvailable();
      if (!available) return false;

      return await _auth.authenticate(
        localizedReason: reason,
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: 'Connexion par empreinte',
            biometricHint: '',
            cancelButton: 'Annuler',
          ),
        ],
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
          sensitiveTransaction: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  // ── Session gardée pour l'empreinte ─────────────────────────────────────────

  /// Garde la session en cours, si l'empreinte est activée.
  static Future<void> memoriserSession() async {
    if (!await isEnabled()) return;
    final session = await ApiService.copieSession();
    if (session == null) return;
    try {
      await _coffre.write(key: _sessionKey, value: jsonEncode(session));
    } catch (e) {
      debugPrint('Session non gardée pour l\'empreinte : $e');
    }
  }

  static Future<Map<String, dynamic>?> _sessionGardee() async {
    try {
      final brut = await _coffre.read(key: _sessionKey);
      return brut == null ? null : jsonDecode(brut) as Map<String, dynamic>;
    } catch (_) {
      // Coffre illisible (ex. données restaurées sur un autre téléphone).
      return null;
    }
  }

  static Future<void> _oublierSession() async {
    try {
      await _coffre.delete(key: _sessionKey);
    } catch (e) {
      debugPrint('Session de l\'empreinte non effacée : $e');
    }
  }

  /// Après une connexion par mot de passe ou Google : si un autre compte avait
  /// activé l'empreinte sur ce téléphone, elle ne doit pas ouvrir celui-ci.
  static Future<void> apresConnexion() async {
    if (!await isEnabled()) return;
    final gardee = await _sessionGardee();
    final actuel = await ApiService.getCurrentUserId();
    // Déconnecté, ou consultation par QR code : la session gardée ne bouge pas.
    if (actuel == null || await ApiService.isViewonly()) return;
    if (gardee != null && gardee['api_user_id'] != actuel) {
      await setEnabled(false);
    } else {
      await memoriserSession();
    }
  }

  /// La page de connexion peut-elle proposer l'empreinte ?
  static Future<bool> connexionPossible() async =>
      await isEnabled() && await isAvailable() && await _sessionGardee() != null;

  /// Demande l'empreinte, puis rouvre la session gardée.
  static Future<ConnexionEmpreinte> seConnecter() async {
    final session = await _sessionGardee();
    if (session == null) return ConnexionEmpreinte.expiree;

    final reconnu = await authenticate(
      reason: 'Ouvrez Mam Buudu avec votre empreinte digitale',
    );
    if (!reconnu) return ConnexionEmpreinte.refusee;

    if (await ApiService.restaurerSession(session)) return ConnexionEmpreinte.ok;
    await _oublierSession();
    return ConnexionEmpreinte.expiree;
  }
}
