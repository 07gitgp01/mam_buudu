import '../models/personne.dart';

/// Petites fonctions d'affichage partagées, alignées sur
/// `src/app/models/personne.model.ts` du web.
class PersonneUi {
  PersonneUi._();

  static String initiales(Personne p) {
    final prenom = (p.prenoms ?? '').trim();
    final nom = ((p.nomUsage?.isNotEmpty == true ? p.nomUsage : p.nomNaissance) ?? '').trim();
    final s = '${prenom.isNotEmpty ? prenom[0] : ''}${nom.isNotEmpty ? nom[0] : ''}';
    return s.isEmpty ? '?' : s.toUpperCase();
  }

  /// Comme le web : les anciennes photos stockées sur le disque éphémère
  /// de Render ne sont plus servies, on affiche les initiales à la place.
  static String? photo(Personne p) {
    final url = p.photoPath;
    if (url == null || url.isEmpty) return null;
    if (url.contains('onrender.com/uploads/')) return null;
    return url;
  }

  static bool estVivant(Personne p) => p.dateDeces == null;

  static String prenom(Personne p) {
    final pr = (p.prenoms ?? '').trim();
    if (pr.isEmpty) return p.nomComplet;
    return pr.split(RegExp(r'\s+')).first;
  }

  /// « de Moussa », « d'Awa ».
  static String de(String nom) =>
      RegExp(r'^[aàâeéèêëiîïoôuùûy]', caseSensitive: false).hasMatch(nom) ? 'd\'$nom' : 'de $nom';

  static String nom(Personne p) =>
      ((p.nomUsage?.isNotEmpty == true ? p.nomUsage : p.nomNaissance) ?? '').trim();

  /// « 1955 · 69 ans », « 1922 – 1998 », ou null si aucune date.
  static String? dates(Personne p, {DateTime? now}) {
    final n = p.dateNaissance;
    final d = p.dateDeces;
    if (n == null && d == null) return null;
    if (d != null) return '${n?.annee ?? '?'} – ${d.annee}';
    final today = now ?? DateTime.now();
    var age = today.year - n!.annee;
    if (n.mois != null &&
        (today.month < n.mois! ||
            (today.month == n.mois! && n.jour != null && today.day < n.jour!))) {
      age--;
    }
    return '${n.annee} · $age ans';
  }

  /// Nombre approximatif de générations, même calcul que le web
  /// (écart entre la naissance la plus ancienne et la plus récente / 25 ans).
  static int generations(List<Personne> personnes) {
    final annees = personnes.map((p) => p.dateNaissance?.annee).whereType<int>().toList();
    if (annees.isEmpty) return personnes.isEmpty ? 0 : 1;
    annees.sort();
    final g = ((annees.last - annees.first) / 25).round();
    return g < 1 ? 1 : g;
  }

  /// Taux de complétion de l'arbre, même calcul que le web
  /// (part des fiches avec date et lieu de naissance).
  static int completion(List<Personne> personnes) {
    if (personnes.isEmpty) return 0;
    final withDate = personnes.where((p) => p.dateNaissance != null).length;
    final withLieu = personnes.where((p) => (p.lieuNaissance ?? '').isNotEmpty).length;
    return ((withDate + withLieu) / (personnes.length * 2) * 100).round();
  }

  /// Prochains anniversaires des personnes vivantes (jour et mois connus).
  static List<Anniversaire> anniversaires(List<Personne> personnes,
      {int dansJours = 60, DateTime? now}) {
    final today = DateTime(
        (now ?? DateTime.now()).year, (now ?? DateTime.now()).month, (now ?? DateTime.now()).day);
    final out = <Anniversaire>[];
    for (final p in personnes) {
      final n = p.dateNaissance;
      if (!estVivant(p) || n == null || n.mois == null || n.jour == null) continue;
      var next = DateTime(today.year, n.mois!, n.jour!);
      if (next.isBefore(today)) next = DateTime(today.year + 1, n.mois!, n.jour!);
      final jours = next.difference(today).inDays;
      if (jours <= dansJours) {
        out.add(Anniversaire(p, next, jours, next.year - n.annee));
      }
    }
    out.sort((a, b) => a.jours.compareTo(b.jours));
    return out;
  }
}

class Anniversaire {
  final Personne personne;
  final DateTime date;
  final int jours;
  final int age;
  const Anniversaire(this.personne, this.date, this.jours, this.age);

  String get quand => switch (jours) {
        0 => "Aujourd'hui",
        1 => 'Demain',
        _ => 'Dans $jours jours',
      };
}
