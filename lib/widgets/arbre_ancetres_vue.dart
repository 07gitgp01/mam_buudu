import 'package:flutter/material.dart';

import '../models/personne.dart';
import '../services/arbre_ancetres.dart';
import '../theme/mb_theme.dart';
import '../utils/personne_ui.dart';
import 'mb/mb_components.dart';

const double _carteL = 168;
const double _carteH = 60;
const double _ecartX = 40;
const double _ecartY = 14;
const double _marge = 24;

/// Vue « Ancêtres » : la personne à gauche, ses parents à droite, et ainsi de
/// suite. [renverse] place la personne à droite.
class ArbreAncetresVue extends StatelessWidget {
  final NoeudAncetre racine;
  final bool renverse;
  final ValueChanged<Personne> onTap;

  const ArbreAncetresVue({
    super.key,
    required this.racine,
    required this.renverse,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final largeur = _marge * 2 + racine.profondeur * (_carteL + _ecartX) + _carteL;
    final cartes = <(NoeudAncetre, Offset)>[];
    final traits = <(Offset, Offset)>[];
    var ligne = 0;

    // Les feuilles se rangent l'une sous l'autre, chaque enfant se place au
    // milieu de ses deux parents.
    double placer(NoeudAncetre n) {
      final x0 = _marge + n.generation * (_carteL + _ecartX);
      final x = renverse ? largeur - x0 - _carteL : x0;
      final double y;
      if (n.pere != null && n.mere != null) {
        final yPere = placer(n.pere!);
        final yMere = placer(n.mere!);
        y = (yPere + yMere) / 2;
        final depart = Offset(renverse ? x : x + _carteL, y);
        final arrivee = renverse ? x - _ecartX : x + _carteL + _ecartX;
        traits.add((depart, Offset(arrivee, yPere)));
        traits.add((depart, Offset(arrivee, yMere)));
      } else {
        y = _marge + _carteH / 2 + ligne++ * (_carteH + _ecartY);
      }
      cartes.add((n, Offset(x, y - _carteH / 2)));
      return y;
    }

    placer(racine);
    final hauteur = _marge * 2 + ligne * (_carteH + _ecartY) - _ecartY;

    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 90),
        child: SingleChildScrollView(
          // Repart du côté de la personne choisie quand on la change ou renverse la vue.
          key: ValueKey('${racine.personne?.id}-$renverse'),
          scrollDirection: Axis.horizontal,
          reverse: renverse,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: box.maxWidth,
              minHeight: box.maxHeight.isFinite
                  ? (box.maxHeight - 90).clamp(0, double.infinity)
                  : 0,
            ),
            child: Center(
              child: SizedBox(
                width: largeur,
                height: hauteur,
                child: CustomPaint(
                  painter: _TraitsPainter(traits, c.primary.withValues(alpha: 0.45)),
                  child: Stack(
                    children: [
                      for (final (n, o) in cartes)
                        Positioned(
                          left: o.dx,
                          top: o.dy,
                          width: _carteL,
                          height: _carteH,
                          child: _Carte(n: n, onTap: onTap),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Carte extends StatelessWidget {
  final NoeudAncetre n;
  final ValueChanged<Personne> onTap;
  const _Carte({required this.n, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final p = n.personne;
    if (p == null) {
      return Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: MBColors.white.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(MBRadius.lg),
          border: Border.all(color: MBColors.border),
        ),
        child: Text(
          n.estMere ? 'Mère inconnue' : 'Père inconnu',
          style: MBText.bodySmall.copyWith(color: MBColors.textSecondary),
        ),
      );
    }
    final bord = n.generation == 0
        ? c.primary
        : switch (p.sexe) {
            'M' => const Color(0xFF93C5FD),
            'F' => const Color(0xFFF9A8D4),
            _ => MBColors.border,
          };
    return MBCard(
      onTap: () => onTap(p),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      radius: BorderRadius.circular(MBRadius.lg),
      border: Border.all(color: bord, width: 1.5),
      child: Row(
        children: [
          MBAvatar(initials: PersonneUi.initiales(p), photo: PersonneUi.photo(p), size: 36),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.nomComplet,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MBText.label,
                ),
                Text(
                  PersonneUi.dates(p) ?? 'Date inconnue',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MBText.bodySmall.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Traits en équerre entre une personne et ses parents.
class _TraitsPainter extends CustomPainter {
  final List<(Offset, Offset)> traits;
  final Color couleur;
  _TraitsPainter(this.traits, this.couleur);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = couleur
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final path = Path();
    for (final (a, b) in traits) {
      final milieu = (a.dx + b.dx) / 2;
      path
        ..moveTo(a.dx, a.dy)
        ..lineTo(milieu, a.dy)
        ..lineTo(milieu, b.dy)
        ..lineTo(b.dx, b.dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_TraitsPainter old) => old.traits != traits || old.couleur != couleur;
}
