import 'dart:math';

import 'package:flutter/material.dart';

import '../models/personne.dart';
import '../services/arbre_ancetres.dart';
import '../theme/mb_theme.dart';
import '../utils/personne_ui.dart';

/// Part de l'éventail : une case d'ancêtre et son secteur (angles en radians).
class PartEventail {
  final NoeudAncetre noeud;
  final double debut;
  final double fin;
  const PartEventail(this.noeud, this.debut, this.fin);
}

/// Découpe le demi-cercle : lignée du père à gauche, de la mère à droite
/// (l'inverse si [renverse]).
List<PartEventail> partsEventail(NoeudAncetre racine, {bool renverse = false}) {
  final parts = <PartEventail>[];
  void ajouter(NoeudAncetre? n, double a, double b) {
    if (n == null) return;
    parts.add(renverse ? PartEventail(n, 3 * pi - b, 3 * pi - a) : PartEventail(n, a, b));
    final m = (a + b) / 2;
    ajouter(n.pere, a, m);
    ajouter(n.mere, m, b);
  }

  ajouter(racine.pere, pi, 1.5 * pi);
  ajouter(racine.mere, 1.5 * pi, 2 * pi);
  return parts;
}

const double _rayonRacine = 54;
const double _anneau = 66;

Path _secteur(PartEventail part, Offset centre) {
  final r1 = _rayonRacine + (part.noeud.generation - 1) * _anneau;
  final angle = part.fin - part.debut;
  return Path()
    ..arcTo(Rect.fromCircle(center: centre, radius: r1 + _anneau), part.debut, angle, true)
    ..arcTo(Rect.fromCircle(center: centre, radius: r1), part.fin, -angle, false)
    ..close();
}

/// Vue « Éventail » : la personne au centre, ses ancêtres en anneaux.
class ArbreEventailVue extends StatefulWidget {
  final NoeudAncetre racine;
  final bool renverse;
  final ValueChanged<Personne> onTap;

  const ArbreEventailVue({
    super.key,
    required this.racine,
    required this.renverse,
    required this.onTap,
  });

  @override
  State<ArbreEventailVue> createState() => _ArbreEventailVueState();
}

class _ArbreEventailVueState extends State<ArbreEventailVue> {
  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final parts = partsEventail(widget.racine, renverse: widget.renverse);
    // Cadre au plus juste : une lignée courte ne rétrécit pas tout le dessin.
    final cadre = parts
        .map((p) => _secteur(p, Offset.zero).getBounds())
        .fold(
          Rect.fromCircle(center: Offset.zero, radius: _rayonRacine),
          (a, b) => a.expandToInclude(b),
        )
        .inflate(8);
    final taille = cadre.size;
    final centre = -cadre.topLeft;

    return InteractiveViewer(
      minScale: 0.8,
      maxScale: 5,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 90),
        child: Center(
          child: FittedBox(
            child: GestureDetector(
              onTapUp: (d) {
                final p = _personneA(d.localPosition - centre, parts);
                if (p != null) widget.onTap(p);
              },
              child: CustomPaint(
                size: taille,
                painter: _EventailPainter(
                  racine: widget.racine.personne!,
                  parts: parts,
                  centre: centre,
                  primary: c.primary,
                  textScaler: MediaQuery.textScalerOf(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Personne? _personneA(Offset o, List<PartEventail> parts) {
    if (o.distance <= _rayonRacine) return widget.racine.personne;
    if (o.dy > 0) return null;
    final gen = ((o.distance - _rayonRacine) / _anneau).ceil();
    final angle = o.direction <= 0 ? o.direction + 2 * pi : o.direction;
    for (final p in parts) {
      if (p.noeud.generation == gen && angle >= p.debut && angle <= p.fin) return p.noeud.personne;
    }
    return null;
  }
}

class _EventailPainter extends CustomPainter {
  final Personne racine;
  final List<PartEventail> parts;
  final Offset centre;
  final Color primary;
  final TextScaler textScaler;

  _EventailPainter({
    required this.racine,
    required this.parts,
    required this.centre,
    required this.primary,
    required this.textScaler,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final part in parts) {
      final n = part.noeud;
      final p = n.personne;
      final angle = part.fin - part.debut;
      final path = _secteur(part, centre);
      canvas.drawPath(
        path,
        Paint()
          ..color = p == null
              ? MBColors.white.withValues(alpha: 0.5)
              : switch (p.sexe) {
                  'M' => const Color(0xFFEFF6FF),
                  'F' => MBColors.pinkBg,
                  _ => MBColors.white,
                },
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = p == null ? MBColors.border : primary.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );

      final rm = _rayonRacine + (n.generation - 0.5) * _anneau;
      final am = (part.debut + part.fin) / 2;
      final police = max(7.0, 13 - n.generation * 1.3);
      _texte(
        canvas,
        centre + Offset.fromDirection(am, rm),
        p == null ? '?' : PersonneUi.prenom(p),
        p == null ? null : _annees(p),
        police: police,
        largeur: min(2 * rm * sin(angle / 2), _anneau * 1.5) - 6,
        couleur: p == null ? MBColors.textMuted : MBColors.textPrimary,
        couleur2: MBColors.textSecondary,
      );
    }

    canvas.drawCircle(centre, _rayonRacine - 2, Paint()..color = primary);
    _texte(
      canvas,
      centre,
      PersonneUi.prenom(racine),
      _annees(racine),
      police: 14,
      largeur: _rayonRacine * 1.7,
      couleur: Colors.white,
      couleur2: Colors.white,
    );
  }

  String? _annees(Personne p) {
    final n = p.dateNaissance?.annee;
    final d = p.dateDeces?.annee;
    if (n == null && d == null) return null;
    return d == null ? '$n' : '${n ?? '?'} – $d';
  }

  void _texte(
    Canvas canvas,
    Offset o,
    String ligne1,
    String? ligne2, {
    required double police,
    required double largeur,
    required Color couleur,
    required Color couleur2,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: ligne1,
        style: MBText.label.copyWith(fontSize: police, color: couleur),
        children: [
          if (ligne2 != null)
            TextSpan(
              text: '\n$ligne2',
              style: MBText.bodySmall.copyWith(fontSize: max(6.5, police - 2.5), color: couleur2),
            ),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textScaler: textScaler.clamp(maxScaleFactor: 1.15),
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: max(12, largeur));
    tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_EventailPainter old) => true;
}
