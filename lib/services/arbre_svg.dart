import 'dart:math';
import '../models/personne.dart';
import '../models/union.dart';

/// Dessine l'arbre de descendance d'une personne en SVG, pour la page
/// « Arbre généalogique » du livret. Le SVG est vectoriel : il reste net à
/// l'impression et s'adapte à la largeur de la page.
class ArbreSvg {
  ArbreSvg._();

  static const _largeur = 168.0;
  static const _hauteur = 64.0;
  static const _ecartX = 16.0;
  static const _ecartY = 44.0;
  static const _marge = 12.0;
  static const _maxGenerations = 8;

  static const _vert = '#15803D';
  static const _vertFonce = '#166534';
  static const _vertFond = '#F0FDF4';
  static const _rose = '#EC4899';
  static const _gris = '#6B7280';

  /// Au-delà de cette largeur (environ 5 cases), l'arbre deviendrait
  /// illisible une fois réduit à la largeur d'une page A4 : on le découpe.
  static const _largeurMax = 5 * _largeur + 4 * _ecartX + 2 * _marge;

  /// Découpe la descendance en dessins lisibles : l'arbre entier s'il tient
  /// sur une page, sinon la personne et ses enfants, puis une branche par
  /// enfant (découpée à son tour si besoin). Renvoie null si la personne
  /// n'a aucun descendant connu.
  static ArbreSvgResultat? generer({
    required Personne racine,
    required List<Personne> toutesPersonnes,
    required Map<String, List<Union>> unionsParPersonne,
    required Map<String, List<Personne>> enfantsParPersonne,
  }) {
    _Dessin? dessiner(Personne p, int generations) => _dessiner(
          racine: p,
          toutesPersonnes: toutesPersonnes,
          unionsParPersonne: unionsParPersonne,
          enfantsParPersonne: enfantsParPersonne,
          generations: generations,
        );

    final complet = dessiner(racine, _maxGenerations);
    if (complet == null) return null;

    final sections = <ArbreSection>[];
    final traites = <String>{};
    void decouper(Personne p, {required bool principal}) {
      if (!traites.add(p.id)) return;
      final entier = principal ? complet : dessiner(p, _maxGenerations);
      if (entier == null) return;
      final titre = principal ? null : 'Branche de ${p.nomComplet}';
      if (entier.largeur <= _largeurMax) {
        sections.add(ArbreSection(titre, entier.svg));
        return;
      }
      // Trop large : la personne et ses enfants, puis chaque branche.
      final haut = dessiner(p, 2)!;
      sections.add(ArbreSection(titre, haut.svg));
      for (final e in haut.racine.enfants) {
        decouper(e.personne, principal: false);
      }
    }

    decouper(racine, principal: true);
    return ArbreSvgResultat(sections, complet.personnes, complet.generations);
  }

  static _Dessin? _dessiner({
    required Personne racine,
    required List<Personne> toutesPersonnes,
    required Map<String, List<Union>> unionsParPersonne,
    required Map<String, List<Personne>> enfantsParPersonne,
    required int generations,
  }) {
    final parId = {for (final p in toutesPersonnes) p.id: p};
    final vus = <String>{};

    _Noeud construire(Personne p, int niveau) {
      vus.add(p.id);
      final conjoints = <Personne>[];
      for (final u in unionsParPersonne[p.id] ?? const <Union>[]) {
        for (final id in u.parentIds) {
          final c = parId[id];
          if (id != p.id && c != null && !conjoints.any((x) => x.id == id)) conjoints.add(c);
        }
      }
      final enfants = <_Noeud>[];
      if (niveau < generations - 1) {
        final liste = <String, Personne>{};
        for (final e in enfantsParPersonne[p.id] ?? const <Personne>[]) {
          liste[e.id] = e;
        }
        final tries = liste.values.where((e) => !vus.contains(e.id)).toList()
          ..sort((a, b) => (a.dateNaissance?.annee ?? 9999).compareTo(b.dateNaissance?.annee ?? 9999));
        for (final e in tries) {
          if (!vus.contains(e.id)) enfants.add(construire(e, niveau + 1));
        }
      }
      return _Noeud(p, conjoints, enfants, niveau);
    }

    final arbre = construire(racine, 0);
    if (arbre.enfants.isEmpty) return null;

    // Largeur de chaque sous-arbre, puis position horizontale.
    double largeur(_Noeud n) {
      final somme = n.enfants.isEmpty
          ? 0.0
          : n.enfants.map(largeur).reduce((a, b) => a + b) + _ecartX * (n.enfants.length - 1);
      n.largeur = max(_largeur, somme);
      return n.largeur;
    }

    largeur(arbre);
    var profondeur = 0;
    var total = 0;
    void placer(_Noeud n, double gauche) {
      n.x = gauche + n.largeur / 2;
      n.y = _marge + n.niveau * (_hauteur + _ecartY);
      profondeur = max(profondeur, n.niveau + 1);
      total++;
      final somme = n.enfants.isEmpty
          ? 0.0
          : n.enfants.map((e) => e.largeur).reduce((a, b) => a + b) + _ecartX * (n.enfants.length - 1);
      var x = gauche + (n.largeur - somme) / 2;
      for (final e in n.enfants) {
        placer(e, x);
        x += e.largeur + _ecartX;
      }
    }

    placer(arbre, _marge);

    final w = arbre.largeur + _marge * 2;
    final h = _marge * 2 + profondeur * _hauteur + (profondeur - 1) * _ecartY;
    final svg = StringBuffer()
      ..write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${_n(w)} ${_n(h)}" ')
      ..write('style="max-width:${_n(w * 1.15)}px;margin:0 auto" ')
      ..write('font-family="Helvetica, Arial, sans-serif" role="img" ')
      ..write('aria-label="Arbre généalogique de ${_xml(racine.nomComplet)}">');

    void liens(_Noeud n) {
      if (n.enfants.isEmpty) return;
      final bas = n.y + _hauteur;
      final milieu = bas + _ecartY / 2;
      svg.write('<path d="M${_n(n.x)} ${_n(bas)}V${_n(milieu)}');
      if (n.enfants.length > 1) {
        svg.write('M${_n(n.enfants.first.x)} ${_n(milieu)}H${_n(n.enfants.last.x)}');
      }
      for (final e in n.enfants) {
        svg.write('M${_n(e.x)} ${_n(milieu)}V${_n(e.y)}');
      }
      svg.write('" fill="none" stroke="#9CA3AF" stroke-width="1.2"/>');
      n.enfants.forEach(liens);
    }

    void boites(_Noeud n) {
      final p = n.personne;
      final gauche = n.x - _largeur / 2;
      final estRacine = n.niveau == 0;
      final accent = p.sexe == 'F' ? _rose : _vert;
      svg
        ..write('<rect x="${_n(gauche)}" y="${_n(n.y)}" width="$_largeur" height="$_hauteur" rx="10" ')
        ..write('fill="${estRacine ? _vertFond : '#FFFFFF'}" stroke="${estRacine ? _vert : '#D1D5DB'}" ')
        ..write('stroke-width="${estRacine ? 1.6 : 1}"/>')
        ..write('<rect x="${_n(gauche + 6)}" y="${_n(n.y + 12)}" width="3" height="${_hauteur - 24}" rx="1.5" fill="$accent"/>');
      final cx = _n(n.x);
      svg.write('<text x="$cx" y="${_n(n.y + 22)}" text-anchor="middle" font-size="11.5" '
          'font-weight="700" fill="$_vertFonce">${_xml(_court(p.nomComplet, 24))}</text>');
      final dates = _dates(p);
      if (dates != null) {
        svg.write('<text x="$cx" y="${_n(n.y + 37)}" text-anchor="middle" font-size="10" '
            'fill="$_gris">${_xml(dates)}</text>');
      }
      if (n.conjoints.isNotEmpty) {
        final noms = n.conjoints.map((c) => _prenom(c)).join(', ');
        svg.write('<text x="$cx" y="${_n(n.y + (dates == null ? 40 : 52))}" text-anchor="middle" '
            'font-size="9.5" font-style="italic" fill="$_gris">${_xml(_court('∞ $noms', 28))}</text>');
      }
      n.enfants.forEach(boites);
    }

    liens(arbre);
    boites(arbre);
    svg.write('</svg>');
    return _Dessin(arbre, svg.toString(), w, total, profondeur);
  }

  static String? _dates(Personne p) {
    final n = p.dateNaissance?.annee;
    final d = p.dateDeces?.annee;
    if (n == null && d == null) return null;
    if (d != null) return '${n ?? '?'} – $d';
    return 'Né${p.sexe == 'F' ? 'e' : ''} en $n';
  }

  static String _prenom(Personne p) {
    final pr = (p.prenoms ?? '').trim();
    return pr.isEmpty ? p.nomComplet : pr.split(RegExp(r'\s+')).first;
  }

  static String _court(String s, int max) => s.length <= max ? s : '${s.substring(0, max - 1)}…';

  static String _n(double v) => v.toStringAsFixed(1);

  static String _xml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}

class ArbreSvgResultat {
  /// Un ou plusieurs dessins, dans l'ordre de lecture.
  final List<ArbreSection> sections;
  final int personnes;
  final int generations;
  const ArbreSvgResultat(this.sections, this.personnes, this.generations);
}

class ArbreSection {
  /// Null pour le premier dessin (la racine).
  final String? titre;
  final String svg;
  const ArbreSection(this.titre, this.svg);
}

class _Dessin {
  final _Noeud racine;
  final String svg;
  final double largeur;
  final int personnes;
  final int generations;
  const _Dessin(this.racine, this.svg, this.largeur, this.personnes, this.generations);
}

class _Noeud {
  final Personne personne;
  final List<Personne> conjoints;
  final List<_Noeud> enfants;
  final int niveau;
  double largeur = 0;
  double x = 0;
  double y = 0;

  _Noeud(this.personne, this.conjoints, this.enfants, this.niveau);
}
