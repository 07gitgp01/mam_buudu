import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/personne.dart';
import '../models/union.dart';
import 'api_service.dart';

/// Erreur renvoyée par l'API (message lisible à montrer à l'utilisateur).
class ArbreException implements Exception {
  final String message;
  final int? statusCode;
  const ArbreException(this.message, {this.statusCode});

  bool get horsLigne => statusCode == null;

  @override
  String toString() => message;
}

/// Résultat d'un rafraîchissement de l'arbre depuis le serveur.
class RafraichissementResult {
  final int personnes;
  final int unions;
  /// Éléments créés hors ligne par une ancienne version de l'app et envoyés
  /// au serveur lors de ce rafraîchissement.
  final int migres;
  /// Éléments locaux que le serveur a refusés (ex. quota) : gardés en local.
  final int nonMigres;

  const RafraichissementResult({
    required this.personnes,
    required this.unions,
    this.migres = 0,
    this.nonMigres = 0,
  });
}

/// Accès « en ligne d'abord » à l'arbre familial, comme le web :
/// - la source de vérité est l'API (/api/personnes, /api/unions) ;
/// - chaque écriture part d'abord au serveur, puis met à jour le cache local ;
/// - SQLite ne sert plus que de cache de consultation (lecture hors ligne).
class ArbreService {
  ArbreService._();
  static final ArbreService instance = ArbreService._();
  factory ArbreService() => instance;

  static String _migrationKey(String familleId) => 'arbre_migration_faite_$familleId';

  Future<Database> get _db => DatabaseHelper.instance.database;

  // ── Lecture : serveur → cache ───────────────────────────────────────────────

  /// Recharge tout l'arbre depuis le serveur et remplace le cache local.
  ///
  /// La première fois, les personnes et unions créées hors ligne par une
  /// ancienne version de l'app (absentes du serveur) y sont envoyées, pour ne
  /// rien perdre.
  Future<RafraichissementResult> rafraichir() async {
    var personnes = await _getList('/api/personnes');
    var unions = await _getList('/api/unions');

    final prefs = await SharedPreferences.getInstance();
    final familleId = prefs.getString('api_famille_id') ?? '';
    var migres = 0;
    var nonMigres = 0;
    final localesAGarder = <String>{};

    if (familleId.isNotEmpty && !(prefs.getBool(_migrationKey(familleId)) ?? false)) {
      final r = await _migrerDonneesLocales(personnes, unions);
      migres = r.migres;
      nonMigres = r.refuses.length;
      localesAGarder.addAll(r.refuses);
      if (migres > 0) {
        personnes = await _getList('/api/personnes');
        unions = await _getList('/api/unions');
      }
      if (nonMigres == 0) await prefs.setBool(_migrationKey(familleId), true);
    }

    await _remplacerCache(personnes, unions, garder: localesAGarder);
    return RafraichissementResult(
      personnes: personnes.length,
      unions: unions.length,
      migres: migres,
      nonMigres: nonMigres,
    );
  }

  // ── Personnes ───────────────────────────────────────────────────────────────

  /// Crée une personne sur le serveur, envoie sa photo si elle est locale,
  /// puis l'ajoute au cache. Renvoie la personne telle que le serveur la connaît.
  Future<Personne> creerPersonne(Personne p) async {
    final res = await _send(() => ApiService.post('/api/personnes', {'id': p.id, ..._personnePayload(p)}));
    var saved = _personneFromServer(_decode(res) as Map<String, dynamic>);
    saved = await _envoyerPhotoSiLocale(saved, p.photoPath);
    await _cachePersonne(saved);
    return saved;
  }

  Future<Personne> modifierPersonne(Personne p) async {
    final res = await _send(() => ApiService.put('/api/personnes/${p.id}', _personnePayload(p)));
    var saved = _personneFromServer(_decode(res) as Map<String, dynamic>);
    saved = await _envoyerPhotoSiLocale(saved, p.photoPath);
    await _cachePersonne(saved);
    return saved;
  }

  Future<void> supprimerPersonne(String id) async {
    await _send(() => ApiService.delete('/api/personnes/$id'));
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete('union_participants', where: 'personne_id = ?', whereArgs: [id]);
      await txn.delete('filiations', where: 'enfant_id = ?', whereArgs: [id]);
      await txn.delete('personnes', where: 'id = ?', whereArgs: [id]);
    });
  }

  // ── Unions ──────────────────────────────────────────────────────────────────

  Future<Union> creerUnion(Union u) async {
    final res = await _send(() => ApiService.post('/api/unions', {'id': u.id, ..._unionPayload(u)}));
    final saved = _unionFromServer(_decode(res) as Map<String, dynamic>, fallback: u);
    await _cacheUnion(saved);
    return saved;
  }

  Future<Union> modifierUnion(Union u) async {
    final res = await _send(() => ApiService.put('/api/unions/${u.id}', _unionPayload(u)));
    final saved = _unionFromServer(_decode(res) as Map<String, dynamic>, fallback: u);
    await _cacheUnion(saved);
    return saved;
  }

  Future<void> supprimerUnion(String id) async {
    await _send(() => ApiService.delete('/api/unions/$id'));
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete('union_participants', where: 'union_id = ?', whereArgs: [id]);
      await txn.delete('filiations', where: 'union_id = ?', whereArgs: [id]);
      await txn.delete('unions', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// Rattache un enfant existant à une union.
  Future<void> ajouterEnfant(String unionId, String enfantId, {int? ordreNaissance}) async {
    await _send(() => ApiService.post('/api/unions/$unionId/enfants', {
          'enfantId': enfantId,
          if (ordreNaissance != null) 'ordreNaissance': ordreNaissance,
        }));
    final db = await _db;
    await db.delete('filiations',
        where: 'union_id = ? AND enfant_id = ?', whereArgs: [unionId, enfantId]);
    await db.insert('filiations', _filiationRow(unionId, enfantId, ordreNaissance ?? 0));
  }

  // ── Conversion serveur ↔ modèle ─────────────────────────────────────────────

  Map<String, dynamic> _personnePayload(Personne p) => {
        'nomNaissance': p.nomNaissance,
        'nomUsage': p.nomUsage,
        'prenoms': p.prenoms,
        'sexe': _sexeApi(p.sexe),
        'dateNaissance': p.dateNaissance?.toStorage(),
        'lieuNaissance': p.lieuNaissance,
        'dateDeces': p.dateDeces?.toStorage(),
        'lieuDeces': p.lieuDeces,
        'biographie': p.biographie,
        'notes': p.notes,
        // photoUrl n'est jamais envoyé ici : la photo passe par
        // /api/uploads/photo, et un champ absent n'est pas modifié par l'API.
      };

  /// L'API n'accepte que M, F ou autre.
  static String? _sexeApi(String? sexe) {
    switch (sexe?.trim().toUpperCase()) {
      case null:
      case '':
        return null;
      case 'M':
      case 'H':
      case 'HOMME':
      case 'MASCULIN':
        return 'M';
      case 'F':
      case 'FEMME':
      case 'FEMININ':
      case 'FÉMININ':
        return 'F';
      default:
        return 'autre';
    }
  }

  Map<String, dynamic> _unionPayload(Union u) => {
        'type': u.type,
        'dateDebut': u.dateDebut?.toStorage(),
        'lieuDebut': u.lieuDebut,
        'dateFin': u.dateFin?.toStorage(),
        'lieuFin': u.lieuFin,
        'notes': u.notes,
        'parentIds': u.parentIds.take(2).toList(),
        'enfantIds': u.enfantIds,
      };

  Personne _personneFromServer(Map<String, dynamic> p) => Personne.fromMap({
        'id': p['id'],
        'nom_naissance': p['nomNaissance'],
        'nom_usage': p['nomUsage'],
        'prenoms': p['prenoms'],
        // Le formulaire mobile utilise X pour « autre ».
        'sexe': p['sexe'] == 'autre' ? 'X' : p['sexe'],
        'date_naissance': p['dateNaissance'],
        'lieu_naissance': p['lieuNaissance'],
        'date_deces': p['dateDeces'],
        'lieu_deces': p['lieuDeces'],
        'biographie': p['biographie'],
        'notes': p['notes'],
        'photo_path': p['photoUrl'],
        'created_at': p['createdAt'],
        'updated_at': p['updatedAt'],
      });

  Union _unionFromServer(Map<String, dynamic> u, {Union? fallback}) {
    List<String> ids(String key, String idKey) => (u[key] as List?)
            ?.map((e) => (e as Map<String, dynamic>)[idKey] as String)
            .toList() ??
        const [];
    final parentIds = ids('participants', 'personneId');
    final enfantIds = ids('filiations', 'enfantId');
    return Union.fromMap(
      {
        'id': u['id'],
        'type': u['type'],
        'date_debut': u['dateDebut'],
        'lieu_debut': u['lieuDebut'],
        'date_fin': u['dateFin'],
        'lieu_fin': u['lieuFin'],
        'notes': u['notes'],
      },
      parentIds: u.containsKey('participants') ? parentIds : (fallback?.parentIds ?? const []),
      enfantIds: u.containsKey('filiations') ? enfantIds : (fallback?.enfantIds ?? const []),
    );
  }

  // ── Cache SQLite ────────────────────────────────────────────────────────────

  Map<String, dynamic> _filiationRow(String unionId, String enfantId, int ordre) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return {
      'id': '$unionId:$enfantId',
      'enfant_id': enfantId,
      'union_id': unionId,
      'type_lien': 'biologique',
      'ordre_naissance': ordre,
      'created_at': now,
      'updated_at': now,
    };
  }

  Map<String, dynamic> _participantRow(String unionId, String personneId, int ordre) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return {
      'union_id': unionId,
      'personne_id': personneId,
      'role': 'conjoint',
      'ordre': ordre,
      'created_at': now,
      'updated_at': now,
    };
  }

  Future<void> _ecrireUnion(DatabaseExecutor db, Union u) async {
    await db.insert('unions', u.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    await db.delete('union_participants', where: 'union_id = ?', whereArgs: [u.id]);
    await db.delete('filiations', where: 'union_id = ?', whereArgs: [u.id]);
    for (var i = 0; i < u.parentIds.length; i++) {
      await db.insert('union_participants', _participantRow(u.id, u.parentIds[i], i),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    for (var i = 0; i < u.enfantIds.length; i++) {
      await db.insert('filiations', _filiationRow(u.id, u.enfantIds[i], i),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> _cachePersonne(Personne p) async {
    final db = await _db;
    await db.insert('personnes', p.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> _cacheUnion(Union u) async {
    final db = await _db;
    await db.transaction((txn) => _ecrireUnion(txn, u));
  }

  Future<void> _remplacerCache(
    List<dynamic> personnes,
    List<dynamic> unions, {
    Set<String> garder = const {},
  }) async {
    final db = await _db;
    final ps = personnes.cast<Map<String, dynamic>>().map(_personneFromServer).toList();
    final us = unions.cast<Map<String, dynamic>>().map((u) => _unionFromServer(u)).toList();

    await db.transaction((txn) async {
      final keep = garder.toList();
      final notIn = keep.isEmpty ? '' : ' WHERE id NOT IN (${List.filled(keep.length, '?').join(',')})';
      final unionNotIn =
          keep.isEmpty ? '' : ' WHERE union_id NOT IN (${List.filled(keep.length, '?').join(',')})';
      await txn.rawDelete('DELETE FROM union_participants$unionNotIn', keep);
      await txn.rawDelete('DELETE FROM filiations$unionNotIn', keep);
      await txn.rawDelete('DELETE FROM unions$notIn', keep);
      await txn.rawDelete('DELETE FROM personnes$notIn', keep);
      for (final p in ps) {
        await txn.insert('personnes', p.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final u in us) {
        await _ecrireUnion(txn, u);
      }
    });
  }

  // ── Migration des données créées hors ligne (anciennes versions) ───────────

  Future<({int migres, Set<String> refuses})> _migrerDonneesLocales(
    List<dynamic> serveurPersonnes,
    List<dynamic> serveurUnions,
  ) async {
    final db = await _db;
    final idsServeur = <String>{
      ...serveurPersonnes.map((e) => (e as Map<String, dynamic>)['id'] as String),
      ...serveurUnions.map((e) => (e as Map<String, dynamic>)['id'] as String),
    };

    final localesP = (await db.query('personnes'))
        .map(Personne.fromMap)
        .where((p) => !idsServeur.contains(p.id))
        .toList();
    final localesU = <Union>[];
    for (final row in await db.query('unions')) {
      final id = row['id'] as String;
      if (idsServeur.contains(id)) continue;
      final parents = (await db.query('union_participants',
              where: 'union_id = ?', whereArgs: [id], orderBy: 'ordre'))
          .map((e) => e['personne_id'] as String)
          .toList();
      final enfants = (await db.query('filiations',
              where: 'union_id = ?', whereArgs: [id], orderBy: 'ordre_naissance'))
          .map((e) => e['enfant_id'] as String)
          .toList();
      localesU.add(Union.fromMap(row, parentIds: parents, enfantIds: enfants));
    }

    var migres = 0;
    final refuses = <String>{};
    final connus = Set<String>.from(idsServeur);

    for (final p in localesP) {
      try {
        await _send(() => ApiService.post('/api/personnes', {'id': p.id, ..._personnePayload(p)}));
        connus.add(p.id);
        migres++;
        if (p.photoPath != null && !p.photoPath!.startsWith('http')) {
          await _uploadPhoto(p.id, p.photoPath!);
        }
      } on ArbreException catch (e) {
        if (e.horsLigne) rethrow;
        refuses.add(p.id);
      }
    }
    for (final u in localesU) {
      final parents = u.parentIds.where(connus.contains).toList();
      if (parents.isEmpty) {
        refuses.add(u.id);
        continue;
      }
      final propre = Union(
        id: u.id,
        type: u.type,
        dateDebut: u.dateDebut,
        lieuDebut: u.lieuDebut,
        dateFin: u.dateFin,
        lieuFin: u.lieuFin,
        notes: u.notes,
        parentIds: parents,
        enfantIds: u.enfantIds.where(connus.contains).toList(),
      );
      try {
        await _send(() => ApiService.post('/api/unions', {'id': propre.id, ..._unionPayload(propre)}));
        migres++;
      } on ArbreException catch (e) {
        if (e.horsLigne) rethrow;
        refuses.add(u.id);
      }
    }
    return (migres: migres, refuses: refuses);
  }

  // ── Photo de profil ─────────────────────────────────────────────────────────

  Future<Personne> _envoyerPhotoSiLocale(Personne saved, String? photoPath) async {
    if (photoPath == null || photoPath.isEmpty || photoPath.startsWith('http')) return saved;
    if (photoPath == saved.photoPath) return saved;
    final url = await _uploadPhoto(saved.id, photoPath);
    if (url == null) return saved;
    return Personne.fromMap({...saved.toMap(), 'photo_path': url});
  }

  /// Envoie une photo locale comme photo de profil. Renvoie l'URL ou null.
  Future<String?> _uploadPhoto(String personneId, String path) async {
    final file = File(path);
    if (!await file.exists()) return null;
    try {
      final token = await ApiService.getToken();
      final req = http.MultipartRequest(
          'POST', Uri.parse('${ApiService.baseUrl}/api/uploads/photo/$personneId'));
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      req.files.add(await http.MultipartFile.fromPath('photo', path));
      final res = await http.Response.fromStream(
          await req.send().timeout(const Duration(seconds: 30)));
      if (res.statusCode != 200 && res.statusCode != 201) return null;
      return (jsonDecode(res.body) as Map<String, dynamic>)['photoUrl'] as String?;
    } catch (_) {
      return null;
    }
  }

  // ── HTTP ────────────────────────────────────────────────────────────────────

  Future<List<dynamic>> _getList(String path) async {
    final res = await _send(() => ApiService.get(path));
    final body = _decode(res);
    return body is List ? body : const [];
  }

  Future<http.Response> _send(Future<http.Response> Function() call) async {
    final http.Response res;
    try {
      res = await call();
    } on SocketException {
      throw const ArbreException('Pas de connexion internet. Réessayez une fois en ligne.');
    } on HttpException {
      throw const ArbreException('Pas de connexion internet. Réessayez une fois en ligne.');
    } on TimeoutException {
      throw const ArbreException('Le serveur ne répond pas. Réessayez dans un instant.');
    } on http.ClientException {
      throw const ArbreException('Pas de connexion internet. Réessayez une fois en ligne.');
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return res;
    String message;
    try {
      message = (jsonDecode(res.body) as Map<String, dynamic>)['error'] as String? ?? '';
    } catch (_) {
      message = '';
    }
    if (message.isEmpty) {
      message = switch (res.statusCode) {
        401 => 'Votre session a expiré. Reconnectez-vous.',
        403 => 'Vous n\'avez pas les droits pour cette action.',
        404 => 'Élément introuvable : il a peut-être été supprimé depuis le web.',
        _ => 'Erreur du serveur (${res.statusCode}).',
      };
    }
    throw ArbreException(message, statusCode: res.statusCode);
  }

  dynamic _decode(http.Response res) => res.body.isEmpty ? null : jsonDecode(res.body);
}
