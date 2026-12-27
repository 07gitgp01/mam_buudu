import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../database/personne_repository.dart';
import '../database/union_repository.dart';
import '../models/date_partielle.dart';
import '../models/timeline_event.dart';
import '../utils/personne_ui.dart';
import 'api_service.dart';

/// Mapping entre les types French acceptés par l'API (mam_buudu-api,
/// /api/timeline) et l'énumération étendue utilisée côté mobile.
const Map<TimelineEventType, String> _typeToApi = {
  TimelineEventType.birth: 'naissance',
  TimelineEventType.marriage: 'mariage',
  TimelineEventType.death: 'deces',
  TimelineEventType.anniversary: 'autre',
  TimelineEventType.graduation: 'succes',
  TimelineEventType.career: 'succes',
  TimelineEventType.travel: 'voyage',
  TimelineEventType.achievement: 'succes',
  TimelineEventType.familyGathering: 'autre',
  TimelineEventType.custom: 'autre',
};

const Map<String, TimelineEventType> _typeFromApi = {
  'naissance': TimelineEventType.birth,
  'mariage': TimelineEventType.marriage,
  'deces': TimelineEventType.death,
  'succes': TimelineEventType.achievement,
  'voyage': TimelineEventType.travel,
  'autre': TimelineEventType.custom,
};

/// Service pour gérer la timeline familiale, synchronisée avec l'API
/// (mam_buudu-api, endpoints /api/timeline).
///
/// Note : l'API ne stocke ni réactions ni commentaires sur les événements de
/// timeline (contrairement aux stories) — ces interactions restent donc
/// locales à la session et ne survivent pas à un `refresh()`.
class TimelineService {
  static final TimelineService _instance = TimelineService._internal();
  factory TimelineService() => _instance;
  TimelineService._internal();

  final List<TimelineEvent> _events = [];
  final StreamController<List<TimelineEvent>> _eventsController =
      StreamController<List<TimelineEvent>>.broadcast();

  List<TimelineEvent> get events => List.unmodifiable(_events);
  Stream<List<TimelineEvent>> get eventsStream => _eventsController.stream;

  Future<void> initialize() async {
    await refresh();
  }

  /// Oublie les événements en mémoire (déconnexion, changement de famille).
  void vider() {
    _events.clear();
    _eventsController.add(_events);
  }

  Future<void> refresh() async {
    final custom = <TimelineEvent>[];
    try {
      final response = await ApiService.get('/api/timeline');
      if (response.statusCode == 200) {
        final list = jsonDecode(response.body) as List<dynamic>;
        for (final j in list) {
          try {
            custom.add(_fromApiJson(j as Map<String, dynamic>));
          } catch (e) {
            // Un événement malformé ne doit pas faire échouer tout le chargement.
            debugPrint('Événement timeline ignoré (parsing invalide): $e');
          }
        }
      }
    } catch (e) {
      debugPrint('Erreur lors du chargement des events: $e');
    }

    // Comme sur le web, on fusionne les événements personnalisés (API) avec
    // les événements générés depuis l'arbre local (naissances/décès/mariages) —
    // sans ça, une famille sans événement custom verrait une timeline vide.
    final auto = await _buildAutoEvents();

    _events
      ..clear()
      ..addAll([...auto, ...custom])
      ..sort((a, b) => b.eventDate.compareTo(a.eventDate));
    _eventsController.add(_events);
  }

  Future<List<TimelineEvent>> _buildAutoEvents() async {
    try {
      final personnes = await PersonneRepository().getAll();
      final unions = await UnionRepository().getAll();
      final personnesById = {for (final p in personnes) p.id: p};
      final events = <TimelineEvent>[];

      for (final p in personnes) {
        final nom = p.nomComplet;
        final genre = p.sexe == 'F' ? 'e' : '';

        if (p.dateNaissance != null) {
          events.add(
            TimelineEvent(
              id: 'auto-naissance-${p.id}',
              title: 'Naissance ${PersonneUi.de(nom)}',
              description: p.lieuNaissance != null
                  ? '$nom est né$genre à ${p.lieuNaissance}.'
                  : '$nom est né$genre dans la famille.',
              type: TimelineEventType.birth,
              eventDate: _dateFromPartielle(p.dateNaissance!),
              metadata: {'precision': _precision(p.dateNaissance!)},
              createdAt: p.createdAt,
              creatorId: '',
              location: p.lieuNaissance,
              isAuto: true,
            ),
          );
        }

        if (p.dateDeces != null) {
          events.add(
            TimelineEvent(
              id: 'auto-deces-${p.id}',
              title: 'Décès ${PersonneUi.de(nom)}',
              description: p.lieuDeces != null
                  ? '$nom nous a quittés à ${p.lieuDeces}.'
                  : '$nom nous a quittés.',
              type: TimelineEventType.death,
              eventDate: _dateFromPartielle(p.dateDeces!),
              metadata: {'precision': _precision(p.dateDeces!)},
              createdAt: p.createdAt,
              creatorId: '',
              location: p.lieuDeces,
              isAuto: true,
            ),
          );
        }
      }

      for (final u in unions) {
        if (u.dateDebut == null) continue;
        final noms = u.parentIds
            .map((id) => personnesById[id]?.nomComplet)
            .whereType<String>()
            .join(' & ');
        events.add(
          TimelineEvent(
            id: 'auto-mariage-${u.id}',
            title: noms.isNotEmpty ? 'Mariage : $noms' : 'Mariage familial',
            description: 'Cérémonie de mariage.',
            type: TimelineEventType.marriage,
            eventDate: _dateFromPartielle(u.dateDebut!),
            metadata: {'precision': _precision(u.dateDebut!)},
            createdAt: DateTime.now(),
            creatorId: '',
            location: u.lieuDebut,
            isAuto: true,
          ),
        );
      }

      return events;
    } catch (e) {
      debugPrint('Erreur lors de la génération des événements auto: $e');
      return [];
    }
  }

  /// Précision d'une date partielle, pour ne pas afficher « 1 janv. »
  /// quand seule l'année est connue : 'annee', 'mois' ou 'jour'.
  String _precision(DatePartielle d) =>
      d.mois == null ? 'annee' : (d.jour == null ? 'mois' : 'jour');

  DateTime _dateFromPartielle(DatePartielle date) {
    return DateTime(date.annee, date.mois ?? 1, date.jour ?? 1);
  }

  TimelineEvent _fromApiJson(Map<String, dynamic> json) {
    return TimelineEvent(
      id: json['id'] as String,
      title: json['titre'] as String,
      description: json['description'] as String? ?? '',
      type: _typeFromApi[json['type']] ?? TimelineEventType.custom,
      eventDate: _parsePartialDate(json['date'] as String),
      metadata: {
        'precision': switch ((json['date'] as String).length) {
          4 => 'annee',
          7 => 'mois',
          _ => 'jour',
        },
      },
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: json['updatedAt'] != null ? DateTime.parse(json['updatedAt'] as String) : null,
      // creatorId est nullable côté API (SetNull si le créateur est supprimé).
      creatorId: json['creatorId'] as String? ?? '',
      // L'API n'a pas de champ "lieu" pour la timeline ; "personne" (sujet de
      // l'événement) est réutilisé ici pour afficher une info contextuelle.
      location: json['personne'] as String?,
    );
  }

  DateTime _parsePartialDate(String date) {
    if (date.length == 4) return DateTime.parse('$date-01-01');
    if (date.length == 7) return DateTime.parse('$date-01');
    return DateTime.parse(date);
  }

  String _formatApiDate(DateTime date) => date.toIso8601String().substring(0, 10);

  /// Créer un nouvel événement
  Future<TimelineEvent?> createEvent({
    required String title,
    required String description,
    required TimelineEventType type,
    required DateTime eventDate,
    List<String> participantIds = const [],
    List<String> mediaUrls = const [],
    String? location,
    double? latitude,
    double? longitude,
    List<String> tags = const [],
    String? category,
    Color? color,
    String? icon,
    TimelineEventImportance importance = TimelineEventImportance.medium,
    TimelineEventVisibility visibility = TimelineEventVisibility.public,
    DateTime? endDate,
    // Date partielle au format de l'API (YYYY, YYYY-MM ou YYYY-MM-DD) :
    // prioritaire sur eventDate quand le jour ou le mois est inconnu.
    String? apiDate,
  }) async {
    try {
      final response = await ApiService.post('/api/timeline', {
        'titre': title,
        'description': description,
        'type': _typeToApi[type] ?? 'autre',
        'date': apiDate ?? _formatApiDate(eventDate),
        if (location != null && location.isNotEmpty) 'personne': location,
      });
      if (response.statusCode != 201) return null;

      final event = _fromApiJson(jsonDecode(response.body) as Map<String, dynamic>);
      _events.insert(0, event);
      _eventsController.add(_events);
      debugPrint('Timeline event créé: ${event.id}');
      return event;
    } catch (e) {
      debugPrint('Erreur lors de la création de l\'event: $e');
      return null;
    }
  }

  /// Mettre à jour un événement
  Future<bool> updateEvent(
    String eventId, {
    String? title,
    String? description,
    TimelineEventType? type,
    DateTime? eventDate,
    DateTime? endDate,
    List<String>? participantIds,
    List<String>? mediaUrls,
    String? location,
    double? latitude,
    double? longitude,
    List<String>? tags,
    String? category,
    Color? color,
    String? icon,
    TimelineEventImportance? importance,
    TimelineEventVisibility? visibility,
    String? apiDate,
  }) async {
    try {
      final index = _events.indexWhere((e) => e.id == eventId);
      if (index == -1) return false;
      final existing = _events[index];

      final response = await ApiService.put('/api/timeline/$eventId', {
        'titre': title ?? existing.title,
        'description': description ?? existing.description,
        'type': _typeToApi[type ?? existing.type] ?? 'autre',
        'date': apiDate ?? _formatApiDate(eventDate ?? existing.eventDate),
        if ((location ?? existing.location) != null) 'personne': location ?? existing.location,
      });
      if (response.statusCode != 200) return false;

      _events[index] = _fromApiJson(jsonDecode(response.body) as Map<String, dynamic>);
      _eventsController.add(_events);
      return true;
    } catch (e) {
      debugPrint('Erreur lors de la mise à jour de l\'event: $e');
      return false;
    }
  }

  /// Supprimer un événement
  Future<bool> deleteEvent(String eventId) async {
    try {
      final response = await ApiService.delete('/api/timeline/$eventId');
      if (response.statusCode != 204) return false;

      _events.removeWhere((e) => e.id == eventId);
      _eventsController.add(_events);
      debugPrint('Timeline event supprimé: $eventId');
      return true;
    } catch (e) {
      debugPrint('Erreur lors de la suppression de l\'event: $e');
      return false;
    }
  }

  /// Ajouter une réaction à un événement (local uniquement, non persisté côté API)
  Future<bool> addReaction(String eventId, String emoji) async {
    try {
      final userId = await ApiService.getCurrentUserId();
      final userName = await ApiService.getCurrentUserName();
      if (userId == null) return false;

      final index = _events.indexWhere((e) => e.id == eventId);
      if (index == -1) return false;
      final event = _events[index];

      final existingReactionIndex = event.reactions.indexWhere((r) => r.userId == userId);
      List<TimelineReaction> updatedReactions;
      final reaction = TimelineReaction(
        id: const Uuid().v4(),
        userId: userId,
        userName: userName,
        emoji: emoji,
        createdAt: DateTime.now(),
      );
      if (existingReactionIndex != -1) {
        updatedReactions = List<TimelineReaction>.from(event.reactions);
        updatedReactions[existingReactionIndex] = reaction;
      } else {
        updatedReactions = [...event.reactions, reaction];
      }

      _events[index] = event.copyWith(reactions: updatedReactions);
      _eventsController.add(_events);
      return true;
    } catch (e) {
      debugPrint('Erreur lors de l\'ajout de la réaction: $e');
      return false;
    }
  }

  /// Ajouter un commentaire à un événement (local uniquement, non persisté côté API)
  Future<bool> addComment(String eventId, String content, {String? parentId}) async {
    try {
      final userId = await ApiService.getCurrentUserId();
      final userName = await ApiService.getCurrentUserName();
      if (userId == null) return false;

      final index = _events.indexWhere((e) => e.id == eventId);
      if (index == -1) return false;
      final event = _events[index];

      final comment = TimelineComment(
        id: const Uuid().v4(),
        userId: userId,
        userName: userName,
        content: content,
        createdAt: DateTime.now(),
        parentId: parentId,
      );

      final updatedComments = List<TimelineComment>.from(event.comments);
      if (parentId != null) {
        final parentIndex = updatedComments.indexWhere((c) => c.id == parentId);
        if (parentIndex != -1) {
          final parent = updatedComments[parentIndex];
          updatedComments[parentIndex] = parent.copyWith(replies: [...parent.replies, comment]);
        }
      } else {
        updatedComments.add(comment);
      }

      _events[index] = event.copyWith(comments: updatedComments);
      _eventsController.add(_events);
      return true;
    } catch (e) {
      debugPrint('Erreur lors de l\'ajout du commentaire: $e');
      return false;
    }
  }

  /// Marquer un événement comme vu (local uniquement, non persisté côté API)
  Future<bool> markEventAsViewed(String eventId) async {
    try {
      final userId = await ApiService.getCurrentUserId();
      if (userId == null) return false;

      final index = _events.indexWhere((e) => e.id == eventId);
      if (index == -1) return false;
      final event = _events[index];

      if (!event.viewerIds.contains(userId)) {
        _events[index] = event.copyWith(
          viewerIds: [...event.viewerIds, userId],
          viewCount: event.viewCount + 1,
        );
        _eventsController.add(_events);
      }
      return true;
    } catch (e) {
      debugPrint('Erreur lors du marquage comme vu: $e');
      return false;
    }
  }

  /// Filtrer les événements
  List<TimelineEvent> filterEvents(TimelineFilter filter) {
    if (filter.isEmpty) return _events;

    return _events.where((event) {
      if (filter.eventTypes != null && !filter.eventTypes!.contains(event.type)) return false;
      if (filter.participantIds != null &&
          !filter.participantIds!.any((id) => event.participantIds.contains(id)))
        return false;
      if (filter.startDate != null && event.eventDate.isBefore(filter.startDate!)) return false;
      if (filter.endDate != null && event.eventDate.isAfter(filter.endDate!)) return false;
      if (filter.importanceLevels != null && !filter.importanceLevels!.contains(event.importance))
        return false;
      if (filter.tags != null && !filter.tags!.any((tag) => event.tags.contains(tag))) return false;
      if (filter.location != null &&
          event.location?.toLowerCase().contains(filter.location!.toLowerCase()) != true)
        return false;
      if (filter.withMediaOnly == true && event.mediaUrls.isEmpty) return false;
      return true;
    }).toList();
  }

  List<TimelineEvent> getEventsByPerson(String personId) {
    return _events
        .where((event) => event.participantIds.contains(personId) || event.creatorId == personId)
        .toList();
  }

  List<TimelineEvent> getEventsByType(TimelineEventType type) {
    return _events.where((event) => event.type == type).toList();
  }

  List<TimelineEvent> getRecentEvents({int days = 30}) {
    final cutoffDate = DateTime.now().subtract(Duration(days: days));
    return _events.where((event) => event.eventDate.isAfter(cutoffDate)).toList();
  }

  List<TimelineEvent> getUpcomingEvents({int days = 30}) {
    final futureDate = DateTime.now().add(Duration(days: days));
    return _events
        .where(
          (event) =>
              event.eventDate.isAfter(DateTime.now()) && event.eventDate.isBefore(futureDate),
        )
        .toList();
  }

  List<TimelineEvent> getTodayEvents() {
    final now = DateTime.now();
    return _events
        .where(
          (event) =>
              event.eventDate.year == now.year &&
              event.eventDate.month == now.month &&
              event.eventDate.day == now.day,
        )
        .toList();
  }

  Map<String, dynamic> getTimelineStats() {
    final totalEvents = _events.length;
    final eventsWithMedia = _events.where((e) => e.mediaUrls.isNotEmpty).length;
    final totalReactions = _events.fold<int>(0, (sum, e) => sum + e.reactions.length);
    final totalComments = _events.fold<int>(0, (sum, e) => sum + e.comments.length);
    final totalViews = _events.fold<int>(0, (sum, e) => sum + e.viewCount);

    final eventsByType = <TimelineEventType, int>{};
    for (final event in _events) {
      eventsByType[event.type] = (eventsByType[event.type] ?? 0) + 1;
    }

    final eventsByImportance = <TimelineEventImportance, int>{};
    for (final event in _events) {
      eventsByImportance[event.importance] = (eventsByImportance[event.importance] ?? 0) + 1;
    }

    return {
      'totalEvents': totalEvents,
      'eventsWithMedia': eventsWithMedia,
      'totalReactions': totalReactions,
      'totalComments': totalComments,
      'totalViews': totalViews,
      'averageReactionsPerEvent': totalEvents > 0 ? totalReactions / totalEvents : 0,
      'averageCommentsPerEvent': totalEvents > 0 ? totalComments / totalEvents : 0,
      'averageViewsPerEvent': totalEvents > 0 ? totalViews / totalEvents : 0,
      'eventsByType': eventsByType,
      'eventsByImportance': eventsByImportance,
    };
  }

  void dispose() {
    _eventsController.close();
  }
}
