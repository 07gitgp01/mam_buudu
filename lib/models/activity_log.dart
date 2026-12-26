import 'package:flutter/material.dart';

/// Entrée du journal d'activité familiale, miroir de GET /api/activity
/// (mam_buudu-api/src/routes/activity.ts).
class ActivityLogEntry {
  final String id;
  final String action;
  final String targetType;
  final String? targetId;
  final Map<String, dynamic>? details;
  final DateTime createdAt;
  final String? auteurNom;

  const ActivityLogEntry({
    required this.id,
    required this.action,
    required this.targetType,
    this.targetId,
    this.details,
    required this.createdAt,
    this.auteurNom,
  });

  factory ActivityLogEntry.fromApiJson(Map<String, dynamic> json) {
    return ActivityLogEntry(
      id: json['id'] as String,
      action: json['action'] as String,
      targetType: json['targetType'] as String,
      targetId: json['targetId'] as String?,
      details: json['details'] as Map<String, dynamic>?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      auteurNom: json['auteurNom'] as String?,
    );
  }

  /// Nom de la cible de l'action (personne, story, événement...) s'il est
  /// présent dans les détails — voir `logActivity` côté API.
  String get cibleNom {
    final d = details;
    if (d == null) return '';
    return (d['nom'] ?? d['noms'] ?? d['titre'] ?? '') as String;
  }
}

class ActivityLabel {
  final String label;
  final IconData icon;
  final Color color;

  const ActivityLabel({required this.label, required this.icon, required this.color});
}

/// Libellés/icônes par type d'action, alignés sur ACTIVITY_LABELS côté web
/// (mam-buudu-web/src/app/models/activity.model.ts).
const Map<String, ActivityLabel> activityLabels = {
  'create_personne': ActivityLabel(label: 'a ajouté', icon: Icons.person_add, color: Color(0xFF2563EB)),
  'update_personne': ActivityLabel(label: 'a modifié', icon: Icons.edit, color: Color(0xFFD97706)),
  'delete_personne': ActivityLabel(label: 'a supprimé', icon: Icons.person_remove, color: Color(0xFFDC2626)),
  'create_union': ActivityLabel(label: 'a créé une union pour', icon: Icons.favorite, color: Color(0xFFDB2777)),
  'delete_union': ActivityLabel(label: 'a supprimé une union', icon: Icons.heart_broken, color: Color(0xFFDC2626)),
  'create_story': ActivityLabel(label: 'a partagé une story', icon: Icons.auto_stories, color: Color(0xFF7C3AED)),
  'delete_story': ActivityLabel(label: 'a supprimé une story', icon: Icons.delete_outline, color: Color(0xFFDC2626)),
  'create_event': ActivityLabel(label: 'a ajouté un événement', icon: Icons.timeline, color: Color(0xFF059669)),
  'update_event': ActivityLabel(label: 'a modifié un événement', icon: Icons.edit_calendar, color: Color(0xFFD97706)),
  'delete_event': ActivityLabel(label: 'a supprimé un événement', icon: Icons.event_busy, color: Color(0xFFDC2626)),
  'import_gedcom': ActivityLabel(label: 'a importé un arbre (GEDCOM)', icon: Icons.upload_file, color: Color(0xFF0891B2)),
};

ActivityLabel labelFor(ActivityLogEntry entry) =>
    activityLabels[entry.action] ?? ActivityLabel(label: entry.action, icon: Icons.history, color: const Color(0xFF6B7280));

class ActivityPage {
  final List<ActivityLogEntry> entries;
  final int page;
  final int totalPages;
  final bool erreur; // vrai si le serveur n'a pas pu répondre

  const ActivityPage({
    required this.entries,
    required this.page,
    required this.totalPages,
    this.erreur = false,
  });

  bool get hasMore => page < totalPages;
}
