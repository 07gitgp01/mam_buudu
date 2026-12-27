import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';
import 'family_story_service.dart';
import 'google_auth_service.dart';
import 'timeline_service.dart';

/// Résultat d'une recherche de famille
class FamilleInfo {
  final String id;
  final String nom;
  final String? lieu;
  const FamilleInfo({required this.id, required this.nom, this.lieu});
  factory FamilleInfo.fromJson(Map<String, dynamic> j) =>
      FamilleInfo(id: j['id'] as String, nom: j['nom'] as String, lieu: j['lieu'] as String?);
}

/// Famille proposée quand un compte Google appartient à plusieurs familles.
class GoogleFamille {
  final String nom;
  final String codeUnique;
  const GoogleFamille({required this.nom, required this.codeUnique});
}

/// Résultat de [ApiService.loginWithGoogle] :
/// - [ok] : session ouverte ;
/// - [familles] non vide : choisir la famille puis rappeler avec son code ;
/// - [noAccount] : aucun compte pour cet e-mail (proposer de créer un espace) ;
/// - [error] : message à afficher.
class GoogleLoginResult {
  final String? error;
  final List<GoogleFamille> familles;
  final bool noAccount;
  final String? email;
  final String? prenom;
  final String? nom;

  const GoogleLoginResult({
    this.error,
    this.familles = const [],
    this.noAccount = false,
    this.email,
    this.prenom,
    this.nom,
  });

  bool get ok => error == null && familles.isEmpty && !noAccount;
}

/// Résultat de [ApiService.createMembre]. [code] vaut `COMPTE_EXISTANT` (numéro
/// connu, hors de la famille) ou `DEJA_MEMBRE` (déjà dans la famille, voir [membre]).
class CreationMembre {
  final String? error;
  final String? code;
  final Map<String, dynamic>? membre;
  const CreationMembre({this.error, this.code, this.membre});
}

class ApiService {
  /// API de production par défaut. Pour tester sur une API locale :
  /// `flutter run --dart-define=API_URL=http://10.0.2.2:3000`
  static const String _baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://mam-buudu-api.onrender.com',
  );
  static const Duration _timeout = Duration(seconds: 15);

  static String get baseUrl => _baseUrl;

  // ── Token JWT ────────────────────────────────────────────────────────────────

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('api_token');
  }

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_token', token);
  }

  static Future<bool> isSessionValid() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('api_token');
    if (token == null) return false;
    final expiry = prefs.getInt('api_session_expiry');
    if (expiry == null) return false;
    return DateTime.now().millisecondsSinceEpoch < expiry;
  }

  static Future<bool> isViewonly() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('api_is_viewonly') ?? false;
  }

  static Future<bool> hasCompletedProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('api_profile_complete') ?? true;
  }

  static const _clesSession = [
    'api_token', 'api_famille_id', 'api_user_id', 'api_user_role',
    'api_session_expiry', 'api_user_nom', 'api_user_prenom',
    'api_user_email', 'api_user_telephone', 'api_famille_nom',
    'api_famille_code', 'api_is_viewonly', 'api_profile_complete',
  ];

  static Future<void> clearToken() async {
    await GoogleAuthService.deconnecter();
    await _viderFamille();
    await _effacerSession();
  }

  /// Efface de l'appareil les données de la famille : cache SQLite et mémoire.
  static Future<void> _viderFamille() async {
    FamilyStoryService().vider();
    TimelineService().vider();
    await DatabaseHelper.instance.clearFamilyData();
  }

  static Future<void> _effacerSession() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in _clesSession) {
      await prefs.remove(key);
    }
  }

  // ── Session gardée pour l'empreinte (voir BiometricService) ─────────────────

  /// Copie de la session en cours, ou null s'il n'y en a pas (ou lecture seule).
  static Future<Map<String, dynamic>?> copieSession() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString('api_token') == null || await isViewonly()) return null;
    return {
      for (final key in _clesSession)
        if (prefs.get(key) != null) key: prefs.get(key),
    };
  }

  /// Rouvre une session gardée. Renvoie false si le serveur ne l'accepte plus.
  /// Hors ligne, la session est rouverte : l'app s'ouvre sur le cache.
  static Future<bool> restaurerSession(Map<String, dynamic> session) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString('api_famille_id') != session['api_famille_id']) {
      await _viderFamille();
    }
    await _effacerSession();
    for (final MapEntry(:key, :value) in session.entries) {
      if (value is bool) await prefs.setBool(key, value);
      if (value is int) await prefs.setInt(key, value);
      if (value is String) await prefs.setString(key, value);
    }
    await prefs.setInt(
      'api_session_expiry',
      DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch,
    );

    try {
      final response = await get('/api/familles/current');
      if (response.statusCode == 401 || response.statusCode == 403) {
        await clearToken();
        return false;
      }
      if (response.statusCode == 200) {
        // Le rôle a pu changer depuis la dernière connexion.
        final membres = (jsonDecode(response.body) as Map)['membres'] as List? ?? [];
        for (final m in membres.cast<Map>()) {
          if ((m['user'] as Map?)?['id'] == session['api_user_id']) {
            await prefs.setString('api_user_role', m['role'] as String);
          }
        }
      }
    } catch (_) {
      // Serveur injoignable : on continue sur le cache.
    }
    return true;
  }

  static Future<Map<String, String>> _authHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Future<void> _saveSession(Map<String, dynamic> body) async {
    await saveToken(body['token'] as String);
    final prefs = await SharedPreferences.getInstance();

    final isViewonlySession = body['isViewonly'] == true;
    await prefs.setBool('api_is_viewonly', isViewonlySession);

    final famille = body['famille'] as Map;
    final nouvelleFamilleId = famille['id'] as String;

    if (!isViewonlySession) {
      final ancienneFamilleId = prefs.getString('api_famille_id');
      if (ancienneFamilleId != null && ancienneFamilleId != nouvelleFamilleId) {
        await _viderFamille();
      }
    }

    await prefs.setInt(
      'api_session_expiry',
      DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch,
    );

    await prefs.setString('api_famille_id', nouvelleFamilleId);
    await prefs.setString('api_famille_nom', famille['nom'] as String? ?? '');
    final code = famille['codeUnique'] as String?;
    if (code != null) await prefs.setString('api_famille_code', code);

    if (isViewonlySession) {
      await prefs.setString('api_user_id', 'viewonly');
      await prefs.setString('api_user_nom', famille['nom'] as String? ?? '');
      await prefs.setString('api_user_prenom', 'Accès');
      await prefs.setString('api_user_role', 'viewonly');
      await prefs.setBool('api_profile_complete', true);
      return;
    }

    final user = body['user'] as Map;
    await prefs.setString('api_user_id', user['id'] as String);
    await prefs.setString('api_user_nom', user['nom'] as String? ?? '');
    await prefs.setString('api_user_prenom', user['prenom'] as String? ?? '');
    await prefs.setString('api_user_email', user['email'] as String? ?? '');
    final tel = user['telephone'] as String?;
    if (tel != null) await prefs.setString('api_user_telephone', tel);
    final role = user['role'] as String?;
    if (role != null) await prefs.setString('api_user_role', role);

    final completed = user['hasCompletedProfile'] as bool? ?? true;
    await prefs.setBool('api_profile_complete', completed);
  }

  // ── Auth ─────────────────────────────────────────────────────────────────────

  static Future<String?> register({
    required String nomFamille,
    String? codeUnique,
    String? lieu,
    String? email,
    String? telephone,
    required String password,
    required String nom,
    required String prenom,
    required String questionSecrete,
    required String reponseSecrete,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/auth/register'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'nomFamille': nomFamille,
              if (codeUnique != null) 'codeUnique': codeUnique,
              if (lieu != null) 'lieu': lieu,
              if (email != null) 'email': email,
              if (telephone != null) 'telephone': telephone,
              'password': password,
              'nom': nom,
              'prenom': prenom,
              'questionSecrete': questionSecrete,
              'reponseSecrete': reponseSecrete,
            }),
          )
          .timeout(_timeout);

      final body = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 201) {
        await _saveSession(body);
        return null;
      }
      return body['error'] as String? ?? 'Erreur inconnue';
    } on http.ClientException {
      return 'Impossible de joindre le serveur. Vérifie ta connexion WiFi.';
    } catch (e) {
      return 'Erreur réseau : $e';
    }
  }

  /// Login unifié — passe exactement l'un des champs email/telephone/username.
  static Future<String?> login({
    required String familleCode,
    required String password,
    String? email,
    String? telephone,
    String? username,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'familleCode': familleCode,
              'password': password,
              if (email != null) 'email': email,
              if (telephone != null) 'telephone': telephone,
              if (username != null) 'username': username,
            }),
          )
          .timeout(_timeout);

      final body = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200) {
        await _saveSession(body);
        return null;
      }
      return body['error'] as String? ?? 'Identifiant ou mot de passe incorrect';
    } on http.ClientException {
      return 'Impossible de joindre le serveur. Vérifie ta connexion WiFi.';
    } catch (e) {
      return 'Erreur réseau : $e';
    }
  }

  // ── Connexion avec Google ───────────────────────────────────────────────────

  /// Envoie l'ID token Google à l'API. Voir [GoogleLoginResult].
  static Future<GoogleLoginResult> loginWithGoogle({
    required String idToken,
    String? familleCode,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/auth/google'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'credential': idToken,
              if (familleCode != null && familleCode.isNotEmpty) 'familleCode': familleCode,
            }),
          )
          .timeout(_timeout);

      final body = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200 && body['needsFamilleChoice'] == true) {
        final familles = (body['familles'] as List)
            .map((f) => GoogleFamille(
                  nom: (f as Map)['nom'] as String? ?? '',
                  codeUnique: f['codeUnique'] as String? ?? '',
                ))
            .toList();
        return GoogleLoginResult(familles: familles);
      }
      if (response.statusCode == 200) {
        await _saveSession(body);
        return const GoogleLoginResult();
      }
      if (response.statusCode == 404 && body['code'] == 'GOOGLE_NO_ACCOUNT') {
        final g = (body['google'] as Map?) ?? const {};
        return GoogleLoginResult(
          noAccount: true,
          email: g['email'] as String?,
          prenom: g['prenom'] as String?,
          nom: g['nom'] as String?,
        );
      }
      return GoogleLoginResult(error: body['error'] as String? ?? 'Connexion avec Google impossible');
    } on http.ClientException {
      return const GoogleLoginResult(error: 'Impossible de joindre le serveur. Vérifie ta connexion.');
    } catch (e) {
      return GoogleLoginResult(error: 'Erreur réseau : $e');
    }
  }

  /// Crée un compte + espace familial à partir d'un compte Google.
  /// Renvoie `null` si tout s'est bien passé, sinon le message d'erreur.
  static Future<String?> registerWithGoogle({
    required String idToken,
    required String nomFamille,
    String? prenom,
    String? nom,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/auth/google/register'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'credential': idToken,
              'nomFamille': nomFamille,
              if (prenom != null && prenom.isNotEmpty) 'prenom': prenom,
              if (nom != null && nom.isNotEmpty) 'nom': nom,
            }),
          )
          .timeout(_timeout);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 201) {
        await _saveSession(body);
        return null;
      }
      return body['error'] as String? ?? 'Erreur inconnue';
    } on http.ClientException {
      return 'Impossible de joindre le serveur. Vérifie ta connexion.';
    } catch (e) {
      return 'Erreur réseau : $e';
    }
  }

  static Future<String?> resetPassword({
    required String email,
    required String questionSecrete,
    required String reponseSecrete,
    required String newPassword,
  }) async {
    try {
      final response = await http
          .post(
            // Réinitialisation par question secrète. /reset-password attend
            // désormais le jeton du lien reçu par e-mail.
            Uri.parse('$_baseUrl/api/auth/reset-password-secret'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email,
              'questionSecrete': questionSecrete,
              'reponseSecrete': reponseSecrete,
              'newPassword': newPassword,
            }),
          )
          .timeout(_timeout);

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200) return null;
      return body['error'] as String? ?? 'Erreur';
    } catch (e) {
      return 'Erreur réseau : $e';
    }
  }

  /// Envoie un lien de réinitialisation par e-mail (comme le web).
  /// L'API répond toujours de la même façon, que l'e-mail existe ou non.
  static Future<String?> forgotPassword(String email) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/api/auth/forgot-password'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email.trim().toLowerCase()}),
          )
          .timeout(_timeout);
      if (response.statusCode == 200) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return body['error'] as String? ?? 'Erreur';
    } catch (e) {
      return 'Impossible de joindre le serveur.';
    }
  }

  /// Change le mot de passe de l'utilisateur connecté.
  static Future<String?> changePassword({
    required String ancien,
    required String nouveau,
  }) async {
    try {
      final response = await post('/api/auth/change-password', {
        'ancienPassword': ancien,
        'nouveauPassword': nouveau,
      });
      if (response.statusCode == 200) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return body['error'] as String? ?? 'Erreur';
    } catch (e) {
      return 'Impossible de joindre le serveur.';
    }
  }

  /// Notifications de l'utilisateur (les 30 dernières, non lues d'abord).
  static Future<({List<Map<String, dynamic>> liste, int nonLues})?> getNotifications() async {
    try {
      final response = await get('/api/notifications');
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final liste = (body['notifications'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      return (liste: liste, nonLues: body['nonLues'] as int? ?? 0);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> lireNotification(String id) async {
    try {
      return (await patch('/api/notifications/$id/lire', {})).statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> toutLireNotifications() async {
    try {
      return (await patch('/api/notifications/tout-lire', {})).statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> supprimerNotification(String id) async {
    try {
      return (await delete('/api/notifications/$id')).statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> completeProfile({
    required String questionSecrete,
    required String reponseSecrete,
    String? telephone,
    String? email,
  }) async {
    try {
      final response = await post('/api/auth/complete-profile', {
        'questionSecrete': questionSecrete,
        'reponseSecrete': reponseSecrete,
        if (telephone != null && telephone.isNotEmpty) 'telephone': telephone,
        if (email != null && email.isNotEmpty) 'email': email,
      });
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('api_profile_complete', true);
        return null;
      }
      return body['error'] as String? ?? 'Erreur';
    } catch (e) {
      return 'Erreur réseau : $e';
    }
  }

  /// Retourne les accès viewonly de la famille (admin/gestionnaire)
  static Future<Map<String, String>?> getViewonlyCredentials() async {
    try {
      final response = await get('/api/auth/viewonly-credentials');
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'username': body['viewonlyUsername'] as String? ?? '',
        'password': body['viewonlyPassword'] as String? ?? '',
        'familleCode': body['familleCode'] as String? ?? '',
      };
    } catch (_) {
      return null;
    }
  }

  /// Régénère le mot de passe lecture seule (invalide l'ancien immédiatement,
  /// donc tout QR d'invitation déjà généré devient caduc).
  static Future<Map<String, String>?> regenerateViewonlyPassword() async {
    try {
      final response = await post('/api/auth/viewonly-credentials/regenerate', {});
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'username': body['viewonlyUsername'] as String? ?? '',
        'password': body['viewonlyPassword'] as String? ?? '',
        'familleCode': body['familleCode'] as String? ?? '',
      };
    } catch (_) {
      return null;
    }
  }

  static Future<List<FamilleInfo>> searchFamilles(String query) async {
    if (query.trim().isEmpty) return [];
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/api/familles/search?q=${Uri.encodeQueryComponent(query)}'))
          .timeout(_timeout);
      if (response.statusCode != 200) return [];
      final list = jsonDecode(response.body) as List<dynamic>;
      return list.map((j) => FamilleInfo.fromJson(j as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<FamilleInfo?> getFamilleByCode(String code) async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/api/familles/by-code/${Uri.encodeComponent(code.toUpperCase())}'))
          .timeout(_timeout);
      if (response.statusCode != 200) return null;
      return FamilleInfo.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Admin/gestionnaire crée un compte pour un membre de la famille.
  /// Seuls telephone + password sont obligatoires ; la question secrète est
  /// demandée au membre lui-même à sa première connexion.
  ///
  /// Si le numéro a déjà un compte, le résultat porte un [CreationMembre.code] ;
  /// rappeler avec [rattacher] pour ajouter ce compte à la famille.
  static Future<CreationMembre> createMembre({
    required String telephone,
    String? email,
    required String password,
    required String nom,
    required String prenom,
    required String role,
    String? personneId,
    bool rattacher = false,
  }) async {
    try {
      final response = await post('/api/auth/membres/create', {
        'telephone': telephone,
        if (email != null && email.isNotEmpty) 'email': email,
        'password': password,
        'nom': nom,
        'prenom': prenom,
        'role': role,
        if (personneId != null) 'personneId': personneId,
        if (rattacher) 'rattacher': true,
      });
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 201 || response.statusCode == 200) {
        return const CreationMembre();
      }
      return CreationMembre(
        error: body['error'] as String? ?? 'Erreur inconnue',
        code: body['code'] as String?,
        membre: body['membre'] as Map<String, dynamic>?,
      );
    } catch (_) {
      return const CreationMembre(
        error: 'Impossible de joindre le serveur. Vérifiez votre connexion.',
      );
    }
  }

  static Future<String?> getCurrentUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('api_user_id');
  }

  static Future<String> getCurrentUserName() async {
    final prefs = await SharedPreferences.getInstance();
    final prenom = prefs.getString('api_user_prenom') ?? '';
    final nom = prefs.getString('api_user_nom') ?? '';
    final name = '$prenom $nom'.trim();
    return name.isEmpty ? 'Moi' : name;
  }

  static Future<bool> userCanEdit() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('api_is_viewonly') == true) return false;
    final role = prefs.getString('api_user_role') ?? '';
    return role == 'admin' || role == 'gestionnaire';
  }

  static Future<List<Map<String, dynamic>>> getFamilleMembers() async {
    final response = await get('/api/familles/current');
    if (response.statusCode != 200) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(body['error'] as String? ?? 'Erreur serveur ${response.statusCode}');
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final raw = body['membres'] as List? ?? [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static Future<String?> changeMemberRole({
    required String userId,
    required String role,
  }) async {
    try {
      final response = await patch('/api/familles/membres/$userId/role', {'role': role});
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200) return null;
      return body['error'] as String? ?? 'Erreur inconnue';
    } catch (e) {
      return 'Erreur réseau : $e';
    }
  }

  static Future<bool> isServerReachable() async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/health'))
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ── Requêtes génériques ──────────────────────────────────────────────────────

  static Future<http.Response> get(String path) async {
    final headers = await _authHeaders();
    return http.get(Uri.parse('$_baseUrl$path'), headers: headers).timeout(_timeout);
  }

  static Future<http.Response> post(String path, Map<String, dynamic> body) async {
    final headers = await _authHeaders();
    return http
        .post(Uri.parse('$_baseUrl$path'), headers: headers, body: jsonEncode(body))
        .timeout(_timeout);
  }

  static Future<http.Response> put(String path, Map<String, dynamic> body) async {
    final headers = await _authHeaders();
    return http
        .put(Uri.parse('$_baseUrl$path'), headers: headers, body: jsonEncode(body))
        .timeout(_timeout);
  }

  static Future<http.Response> patch(String path, Map<String, dynamic> body) async {
    final headers = await _authHeaders();
    return http
        .patch(Uri.parse('$_baseUrl$path'), headers: headers, body: jsonEncode(body))
        .timeout(_timeout);
  }

  static Future<http.Response> delete(String path) async {
    final headers = await _authHeaders();
    return http.delete(Uri.parse('$_baseUrl$path'), headers: headers).timeout(_timeout);
  }

  /// Upload un média (photo/vidéo) de story vers Cloudinary via l'API.
  /// Retourne `{mediaUrl, mediaType}` ou `null` en cas d'échec.
  /// Export GEDCOM de l'arbre (même fichier que le bouton du web).
  /// Renvoie le texte du fichier, ou null en cas d'échec.
  static Future<String?> exportGedcom() async {
    try {
      final response = await get('/api/export/gedcom');
      if (response.statusCode != 200) return null;
      return utf8.decode(response.bodyBytes);
    } catch (_) {
      return null;
    }
  }

  /// Import GEDCOM. L'API ne l'accepte que si l'arbre est encore vide.
  /// Renvoie (erreur, personnes créées, unions créées).
  static Future<({String? erreur, int personnes, int unions})> importGedcom(File file) async {
    try {
      final token = await getToken();
      final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/api/import/gedcom'));
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath('fichier', file.path));
      final streamed = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamed);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 201) {
        return (
          erreur: null,
          personnes: body['personnesCreees'] as int? ?? 0,
          unions: body['unionsCreees'] as int? ?? 0,
        );
      }
      return (erreur: body['error'] as String? ?? 'Import impossible', personnes: 0, unions: 0);
    } catch (_) {
      return (erreur: 'Impossible de joindre le serveur.', personnes: 0, unions: 0);
    }
  }

  static Future<Map<String, dynamic>?> uploadStoryMedia(File file) async {
    try {
      final token = await getToken();
      final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/api/uploads/story-media'));
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath('media', file.path));
      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode != 200) return null;
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Upload un message vocal de story vers Cloudinary via l'API.
  /// Retourne `{mediaUrl, mediaType, duration}` ou `null` en cas d'échec.
  static Future<Map<String, dynamic>?> uploadStoryAudio(File file) async {
    try {
      final token = await getToken();
      final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/api/uploads/story-audio'));
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath('audio', file.path));
      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode != 200) return null;
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Upload une photo dans l'album d'une personne (galerie).
  /// Retourne le photo créé (JSON brut) ou `null` en cas d'échec.
  static Future<Map<String, dynamic>?> uploadAlbumPhoto(
    String personneId,
    File file, {
    String? caption,
    String? datePrise,
    String? lieuPrise,
    List<String>? notifyUserIds,
  }) async {
    try {
      final token = await getToken();
      final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/api/photos/$personneId'));
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath('photo', file.path));
      if (caption != null) request.fields['caption'] = caption;
      if (datePrise != null) request.fields['datePrise'] = datePrise;
      if (lieuPrise != null) request.fields['lieuPrise'] = lieuPrise;
      if (notifyUserIds != null) request.fields['notifyUserIds'] = jsonEncode(notifyUserIds);
      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode != 201) return null;
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }
}
