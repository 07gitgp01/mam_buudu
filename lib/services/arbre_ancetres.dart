import 'dart:math';

import '../models/personne.dart';
import '../models/union.dart';

/// Case de l'arbre des ancêtres. [personne] est nulle quand le parent est
/// inconnu ; seules les cases connues ont un père et une mère.
class NoeudAncetre {
  final Personne? personne;

  /// 0 = personne de départ, 1 = parents, 2 = grands-parents…
  final int generation;
  final bool estMere;
  final NoeudAncetre? pere;
  final NoeudAncetre? mere;

  const NoeudAncetre({
    required this.personne,
    required this.generation,
    this.estMere = false,
    this.pere,
    this.mere,
  });

  int get profondeur =>
      max(generation, max(pere?.profondeur ?? generation, mere?.profondeur ?? generation));
}

/// Ascendance d'une personne, mêmes règles que les vues « Ancêtres » et
/// « Éventail » du web.
class ArbreAncetres {
  final Map<String, Personne> personnes;
  final Map<String, Union> _unionParEnfant;

  ArbreAncetres({required this.personnes, required List<Union> unions})
    : _unionParEnfant = {
        for (final u in unions.reversed)
          for (final e in u.enfantIds) e: u,
      };

  /// Père et mère connus. Un parent au sexe non renseigné (ou deux parents du
  /// même sexe) prend la place restée libre.
  (String?, String?) parents(String id) {
    final ids = (_unionParEnfant[id]?.parentIds ?? const <String>[])
        .where(personnes.containsKey)
        .toList();
    String? pere, mere;
    for (final p in ids) {
      final sexe = personnes[p]!.sexe;
      if (sexe == 'M') pere ??= p;
      if (sexe == 'F') mere ??= p;
    }
    for (final p in ids) {
      if (p == pere || p == mere) continue;
      if (pere == null) {
        pere = p;
      } else {
        mere ??= p;
      }
    }
    return (pere, mere);
  }

  NoeudAncetre? construire(String id, {int generations = 5}) =>
      personnes.containsKey(id) ? _noeud(id, 0, generations, false) : null;

  NoeudAncetre _noeud(String? id, int gen, int maxGen, bool estMere) {
    final p = id == null ? null : personnes[id];
    if (p == null || gen >= maxGen) {
      return NoeudAncetre(personne: p, generation: gen, estMere: estMere);
    }
    final (pere, mere) = parents(p.id);
    return NoeudAncetre(
      personne: p,
      generation: gen,
      estMere: estMere,
      pere: _noeud(pere, gen + 1, maxGen, false),
      mere: _noeud(mere, gen + 1, maxGen, true),
    );
  }

  /// Personne la plus parlante à l'ouverture : celle dont l'ascendance connue
  /// remonte le plus loin.
  String? departParDefaut() {
    String? meilleur;
    var record = -1;
    for (final id in personnes.keys) {
      final n = _remontee(id, {});
      if (n > record) {
        record = n;
        meilleur = id;
      }
    }
    return meilleur;
  }

  int _remontee(String id, Set<String> chemin) {
    if (!chemin.add(id)) return 0; // boucle dans les données
    final (pere, mere) = parents(id);
    final n = [
      for (final p in [pere, mere])
        if (p != null) 1 + _remontee(p, chemin),
    ].fold(0, max);
    chemin.remove(id);
    return n;
  }
}
