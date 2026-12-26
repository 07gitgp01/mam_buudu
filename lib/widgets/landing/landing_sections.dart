import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../../theme/mb_theme.dart';

/// Sections de l'écran de bienvenue, dans l'ordre de la page d'accueil du web.
/// Si un texte change ici, le changer aussi dans `landing.component.*` du web.

const _encreOr = Color(0xFF3B1D08);
const _sable = Color(0xFFFBF4EC);
const _texteDoux = Color(0xFF4B5563);
const _filet = Color(0xFFE6EBE8);

/// Largeur de lecture sur tablette ; sans effet sur téléphone.
const double _largeurMax = 560;

/// Un plan tel que renvoyé par `/api/subscription/plans`.
class PlanTarif {
  final String nom;
  final String label;

  /// FCFA par mois.
  final int prix;

  /// FCFA pour 12 mois, calculé par l'API ; absent si l'offre n'est pas ouverte.
  final int? prixAnnuel;
  final List<String> points;

  const PlanTarif({
    required this.nom,
    required this.label,
    required this.prix,
    required this.points,
    this.prixAnnuel,
  });

  factory PlanTarif.fromJson(Map<String, dynamic> j) => PlanTarif(
    nom: j['nom'] as String,
    label: j['label'] as String,
    prix: (j['prix'] as num).toInt(),
    prixAnnuel: (j['prixAnnuel'] as num?)?.toInt(),
    points: (j['features'] as List? ?? const []).cast<String>(),
  );
}

class _Section extends StatelessWidget {
  final String surtitre;
  final String titre;
  final String? texte;
  final Color fond;
  final double margeHaute;
  final List<Widget> children;

  const _Section({
    required this.surtitre,
    required this.titre,
    required this.children,
    this.texte,
    this.fond = Colors.white,
    this.margeHaute = 60,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: fond,
      padding: EdgeInsets.fromLTRB(MBSpace.xl, margeHaute, MBSpace.xl, 60),
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _largeurMax),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(width: 26, height: 2, color: MBColors.terre),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(surtitre, style: MBText.title.copyWith(color: MBColors.terre)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Semantics(header: true, child: Text(titre, style: _titre)),
            if (texte != null) ...[
              const SizedBox(height: 14),
              Text(
                texte!,
                style: MBText.body.copyWith(fontSize: 15, height: 1.6, color: _texteDoux),
              ),
            ],
            const SizedBox(height: 28),
            ...children,
          ],
        ),
      ),
    );
  }
}

TextStyle get _titre => MBText.display.copyWith(fontSize: 28, height: 1.16, letterSpacing: -0.8);

/// Scène du village sur fond sombre, avec un voile pour la lisibilité.
class _FondVillage extends StatelessWidget {
  final double voile;
  const _FondVillage({required this.voile});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c.night, c.primaryDark],
            ),
          ),
        ),
        SvgPicture.asset(
          'assets/images/accueil/scene_village.svg',
          fit: BoxFit.cover,
          alignment: const Alignment(0.5, 1),
          excludeFromSemantics: true,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.1, voile, 1],
              colors: [c.night, c.night.withValues(alpha: 0.74), c.night.withValues(alpha: 0)],
            ),
          ),
        ),
      ],
    );
  }
}

class _Boutons extends StatelessWidget {
  final VoidCallback onCreer;
  final VoidCallback onSeConnecter;
  const _Boutons({required this.onCreer, required this.onSeConnecter});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: onCreer,
          style: FilledButton.styleFrom(
            backgroundColor: MBColors.terreClaire,
            foregroundColor: _encreOr,
            minimumSize: const Size(64, 52),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(child: Text('Créer l\'arbre de ma famille', textAlign: TextAlign.center)),
              SizedBox(width: 10),
              Icon(Icons.arrow_forward_rounded, size: 20),
            ],
          ),
        ),
        const SizedBox(height: MBSpace.md),
        OutlinedButton(
          onPressed: onSeConnecter,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: Colors.white.withValues(alpha: 0.08),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.42)),
            minimumSize: const Size(64, 52),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          child: const Text('J\'ai un code famille'),
        ),
      ],
    );
  }
}

/// Cadre de téléphone autour d'une capture de l'app.
class _Telephone extends StatelessWidget {
  final String image;
  final String description;
  final double largeur;
  const _Telephone({required this.image, required this.description, required this.largeur});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: largeur,
      padding: EdgeInsets.all(largeur * 0.03),
      decoration: BoxDecoration(
        color: const Color(0xFF0B1510),
        borderRadius: BorderRadius.circular(largeur * 0.15),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        boxShadow: const [
          BoxShadow(color: Color(0x4006140D), blurRadius: 36, offset: Offset(0, 18)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(largeur * 0.12),
        child: AspectRatio(
          aspectRatio: 390 / 844,
          child: _Capture(image: image, description: description),
        ),
      ),
    );
  }
}

class _Capture extends StatelessWidget {
  final String image;
  final String? description;
  const _Capture({required this.image, this.description});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/bienvenue/$image.webp',
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      semanticLabel: description,
      excludeFromSemantics: description == null,
    );
  }
}

// ── Héros ──────────────────────────────────────────────────────────────

class LandingHero extends StatelessWidget {
  final VoidCallback onCreer;
  final VoidCallback onSeConnecter;
  const LandingHero({super.key, required this.onCreer, required this.onSeConnecter});

  @override
  Widget build(BuildContext context) {
    final doux = Colors.white.withValues(alpha: 0.88);
    return Stack(
      children: [
        const Positioned.fill(child: _FondVillage(voile: 0.55)),
        Padding(
          padding: EdgeInsets.fromLTRB(
            MBSpace.xl,
            MediaQuery.paddingOf(context).top + 84,
            MBSpace.xl,
            104,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _largeurMax),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text.rich(
                      const TextSpan(
                        text: 'L\'histoire de votre famille, ',
                        children: [
                          TextSpan(
                            text: 'racontée par les siens',
                            style: TextStyle(color: MBColors.terreClaire),
                          ),
                        ],
                      ),
                      style: MBText.display.copyWith(
                        fontSize: 34,
                        height: 1.13,
                        letterSpacing: -1,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: MBSpace.lg),
                  Text(
                    'L\'arbre, les photos et la voix des aînés, réunis dans un espace réservé '
                    'à votre famille. Au village comme à l\'étranger.',
                    style: MBText.body.copyWith(fontSize: 15.5, height: 1.6, color: doux),
                  ),
                  const SizedBox(height: 28),
                  _Boutons(onCreer: onCreer, onSeConnecter: onSeConnecter),
                  const SizedBox(height: MBSpace.xl),
                  Wrap(
                    spacing: 22,
                    runSpacing: 8,
                    children: [
                      for (final p in const [
                        'Gratuit jusqu\'à 50 membres',
                        'Privé par défaut',
                        'Unions multiples',
                      ])
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const _Puce(MBColors.terreClaire),
                            const SizedBox(width: 9),
                            Flexible(
                              child: Text(p, style: MBText.body.copyWith(color: doux)),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 40),
                  Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const _Telephone(
                          image: 'accueil',
                          largeur: 240,
                          description:
                              'Accueil de l\'application : la famille Sawadogo, 13 membres',
                        ),
                        const Positioned(left: -26, bottom: 74, child: _Rappel()),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Puce extends StatelessWidget {
  final Color couleur;
  const _Puce(this.couleur);

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    decoration: BoxDecoration(color: couleur, shape: BoxShape.circle),
  );
}

/// Exemple de rappel d'anniversaire posé sur le téléphone (décoratif).
class _Rappel extends StatelessWidget {
  const _Rappel();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      // Fait partie de l'illustration : garde sa taille, comme la capture.
      child: MediaQuery.withNoTextScaling(
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(MBRadius.card),
            boxShadow: const [
              BoxShadow(color: Color(0x59000000), blurRadius: 30, offset: Offset(0, 14)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: MBColors.terreBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.cake_rounded, color: MBColors.terre, size: 20),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Anniversaire de Salamata', style: MBText.label),
                  Text(
                    'Demain, pensez à l\'appeler',
                    style: MBText.bodySmall.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Repères ────────────────────────────────────────────────────────────

class LandingReperes extends StatelessWidget {
  const LandingReperes({super.key});

  static const _reperes = [
    ('Pour commencer', '50', 'membres gratuits', 'de quoi réunir trois ou quatre générations'),
    ('Souvenirs', '3', 'formats', 'photo, vidéo et récit audio'),
    ('Dates', '0', 'date obligatoire', 'une année suffit, ou rien si personne ne s\'en souvient'),
    ('Accès', '1', 'code famille', 'à partager avec vos proches'),
  ];

  @override
  Widget build(BuildContext context) {
    // Remonte sur le héros, comme sur le web.
    return Transform.translate(
      offset: const Offset(0, -60),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: MBSpace.xl),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: _largeurMax),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(color: Color(0x240F2A1E), blurRadius: 44, offset: Offset(0, 18)),
              ],
            ),
            child: Column(
              children: [_ligne(context, 0), const Divider(height: 1), _ligne(context, 2)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _ligne(BuildContext context, int i) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _case(context, _reperes[i])),
        const VerticalDivider(width: 1, color: MBColors.borderLight),
        Expanded(child: _case(context, _reperes[i + 1])),
      ],
    ),
  );

  Widget _case(BuildContext context, (String, String, String, String) r) {
    final vert = context.mb.primaryDark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 20, 12, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.$1, style: MBText.bodySmall),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              text: r.$2,
              style: MBText.display.copyWith(fontSize: 32, height: 1.15, color: vert),
              children: [
                TextSpan(
                  text: ' ${r.$3}',
                  style: MBText.title.copyWith(fontSize: 13, letterSpacing: 0, color: vert),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(r.$4, style: MBText.bodySmall),
        ],
      ),
    );
  }
}

// ── Fonctionnalités et étapes ──────────────────────────────────────────

class LandingPiliers extends StatelessWidget {
  const LandingPiliers({super.key});

  static const _piliers = [
    (
      Icons.account_tree_rounded,
      'L\'arbre',
      'arbre',
      [
        'Plusieurs unions par personne',
        'Coépouses et enfants de chaque lit',
        'Lieu de naissance et de résidence',
        'Export GEDCOM',
      ],
    ),
    (
      Icons.mic_rounded,
      'Les souvenirs',
      'stories',
      [
        'La voix des aînés, enregistrée',
        'Photos et vidéos de famille',
        'Réactions et commentaires',
        'Conservés dans les archives',
      ],
    ),
    (
      Icons.event_rounded,
      'Les grands moments',
      'evenements',
      [
        'Naissances, mariages, décès',
        'Réussites et voyages',
        'Rappels d\'anniversaire',
        'Frise remplie depuis l\'arbre',
      ],
    ),
  ];

  static const _etapes = [
    ('Créez l\'espace', 'Un compte, le nom de la famille, et votre code est prêt.'),
    ('Ajoutez les premiers', 'Vous, vos parents, vos grands-parents. Les dates peuvent attendre.'),
    ('Partagez le code', 'Oncles, tantes et cousins vous rejoignent où qu\'ils soient.'),
    ('Faites parler les aînés', 'Chaque récit reste attaché à la mémoire de la famille.'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return _Section(
      // Le bandeau de repères, remonté de 60, laisse déjà cet espace.
      margeHaute: 4,
      surtitre: 'Ce que vous gardez',
      titre: 'Les noms, les voix et les grands jours',
      texte:
          'Un arbre seul ne dit pas tout. Mam Buudu relie chaque personne à ses '
          'souvenirs et aux moments qui ont compté.',
      children: [
        for (var i = 0; i < _piliers.length; i++) ...[
          _Pilier(
            icone: _piliers[i].$1,
            titre: _piliers[i].$2,
            image: _piliers[i].$3,
            points: _piliers[i].$4,
            fond: i == 1 ? const [Color(0xFFC9713A), Color(0xFF7A3A10)] : [c.primaryDark, c.night],
          ),
          const SizedBox(height: 18),
        ],
        const SizedBox(height: 26),
        Text('De la première fiche à toute la famille', style: MBText.h1),
        const SizedBox(height: MBSpace.lg),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: _filet),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            children: [
              for (var i = 0; i < _etapes.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: _filet),
                _Etape(
                  numero: i + 1,
                  titre: _etapes[i].$1,
                  texte: _etapes[i].$2,
                  derniere: i == _etapes.length - 1,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Pilier extends StatelessWidget {
  final IconData icone;
  final String titre;
  final String image;
  final List<String> points;
  final List<Color> fond;

  const _Pilier({
    required this.icone,
    required this.titre,
    required this.image,
    required this.points,
    required this.fond,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _filet),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 210,
            alignment: Alignment.bottomCenter,
            padding: const EdgeInsets.only(top: 26),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: fond,
              ),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              child: SizedBox(width: 250, height: 184, child: _Capture(image: image)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: c.primaryBg,
                        borderRadius: BorderRadius.circular(MBRadius.lg),
                      ),
                      child: Icon(icone, color: c.primary, size: 21),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(titre, style: MBText.h2)),
                  ],
                ),
                const SizedBox(height: 14),
                for (final p in points)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 7),
                          child: _Puce(Color(0xFFD98545)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(p, style: MBText.body.copyWith(color: _texteDoux)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Etape extends StatelessWidget {
  final int numero;
  final String titre;
  final String texte;
  final bool derniere;
  const _Etape({
    required this.numero,
    required this.titre,
    required this.texte,
    required this.derniere,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: derniere ? context.mb.primaryDark : const Color(0xFFFFE9D8),
            child: Text(
              '$numero',
              textScaler: TextScaler.noScaling,
              style: MBText.title.copyWith(color: derniere ? Colors.white : MBColors.terre),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titre, style: MBText.h3.copyWith(fontSize: 15)),
                const SizedBox(height: 2),
                Text(texte, style: MBText.bodySmall.copyWith(fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Accès ──────────────────────────────────────────────────────────────

class LandingAcces extends StatelessWidget {
  const LandingAcces({super.key});

  static const _roles = [
    (Icons.admin_panel_settings_rounded, 'Administrateur', 'gère l\'espace et les rôles'),
    (Icons.edit_note_rounded, 'Gestionnaire', 'complète l\'arbre'),
    (Icons.groups_rounded, 'Membre', 'consulte et partage ses souvenirs'),
    (Icons.visibility_rounded, 'Consultation', 'regarde, sans rien modifier'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return _Section(
      fond: _sable,
      surtitre: 'Accès et confidentialité',
      titre: 'Un seul code, et chacun a sa place',
      texte:
          'Vous partagez le code de la famille, puis vous décidez qui complète l\'arbre et '
          'qui le consulte.',
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 36, 18, 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c.night, c.night, c.primaryDark],
            ),
            boxShadow: const [
              BoxShadow(color: Color(0x330F2A1E), blurRadius: 40, offset: Offset(0, 20)),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0x6606140D),
                  border: Border.all(color: MBColors.terreClaire, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: MBColors.terreClaire.withValues(alpha: 0.12),
                      spreadRadius: 12,
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(26),
                // Texte agrandi : le contenu se réduit pour rester dans le cercle.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SvgPicture.asset(
                        'assets/images/logo_blanc.svg',
                        width: 54,
                        height: 54,
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(height: 8),
                      Text('Votre famille', style: MBText.h2.copyWith(color: Colors.white)),
                      Text(
                        'un code unique',
                        style: MBText.body.copyWith(color: MBColors.terreClaire),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              for (final r in _roles)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(MBRadius.card),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 21,
                        backgroundColor: c.primaryDark,
                        child: Icon(r.$1, color: MBColors.terreClaire, size: 21),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.$2, style: MBText.h3.copyWith(fontSize: 15)),
                            Text(r.$3, style: MBText.bodySmall.copyWith(fontSize: 13)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Galerie ────────────────────────────────────────────────────────────

class LandingGalerie extends StatelessWidget {
  const LandingGalerie({super.key});

  static const _ecrans = [
    ('accueil', 'L\'accueil', 'La famille et ses nouvelles, dès l\'ouverture.'),
    ('arbre', 'L\'arbre', 'Génération par génération, ou en graphe.'),
    ('stories', 'Les stories', 'Récits, photos et voix de la famille.'),
    ('evenements', 'Les événements', 'La frise des naissances et des unions.'),
  ];

  @override
  Widget build(BuildContext context) {
    return _Section(
      surtitre: 'Dans l\'application',
      titre: 'Toute la famille dans votre poche',
      texte:
          'Enregistrez la voix d\'un aîné sur place, ajoutez une naissance le jour même, '
          'retrouvez un cousin en deux gestes.',
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final e in _ecrans)
                Container(
                  width: 210,
                  margin: const EdgeInsets.only(right: 20),
                  child: Column(
                    children: [
                      _Telephone(image: e.$1, largeur: 210, description: 'Écran : ${e.$2}'),
                      const SizedBox(height: 20),
                      Text(e.$2, textAlign: TextAlign.center, style: MBText.h3),
                      const SizedBox(height: 2),
                      Text(
                        e.$3,
                        textAlign: TextAlign.center,
                        style: MBText.bodySmall.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: MBSpace.xl),
        Text(
          'Écrans de l\'application, avec une famille de démonstration.',
          textAlign: TextAlign.center,
          style: MBText.bodySmall,
        ),
      ],
    );
  }
}

// ── Tarifs ─────────────────────────────────────────────────────────────

class LandingTarifs extends StatefulWidget {
  final List<PlanTarif> plans;
  final VoidCallback onChoisir;
  const LandingTarifs({super.key, required this.plans, required this.onChoisir});

  @override
  State<LandingTarifs> createState() => _LandingTarifsState();
}

class _LandingTarifsState extends State<LandingTarifs> {
  bool _annee = false;

  /// Un plan payant avec prix annuel, ou null : le choix Mois / Année est alors masqué.
  PlanTarif? get _planAnnuel {
    for (final p in widget.plans) {
      if (p.prix > 0 && (p.prixAnnuel ?? 0) > 0) return p;
    }
    return null;
  }

  int _montant(PlanTarif p) => _annee ? p.prixAnnuel ?? p.prix : p.prix;

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final ref = _planAnnuel;
    final offerts = ref == null ? 0 : 12 - (ref.prixAnnuel! / ref.prix).ceil();
    return _Section(
      fond: _sable,
      surtitre: 'Tarifs',
      titre: 'Un plan pour chaque famille',
      texte: 'Commencez gratuitement, évoluez quand votre arbre grandit.',
      children: [
        if (ref != null) ...[
          _ChoixPeriode(
            annee: _annee,
            moisOfferts: offerts,
            onChange: (v) => setState(() => _annee = v),
          ),
          const SizedBox(height: 20),
        ],
        for (final p in widget.plans)
          Container(
            margin: const EdgeInsets.only(bottom: 18),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: p.nom == 'premium' ? c.primary : _filet,
                width: p.nom == 'premium' ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(p.label, style: MBText.h3),
                    if (p.nom == 'premium')
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: MBColors.terreBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Le plus populaire',
                          style: MBText.label.copyWith(color: MBColors.terre),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text.rich(
                  TextSpan(
                    text: p.prix == 0
                        ? 'Gratuit'
                        : '${NumberFormat.decimalPattern('fr_FR').format(_montant(p))} FCFA',
                    style: MBText.display.copyWith(fontSize: 28),
                    children: [
                      if (p.prix > 0)
                        TextSpan(
                          text: _annee && p.prixAnnuel != null ? ' /an' : ' /mois',
                          style: MBText.bodySmall.copyWith(fontSize: 13, letterSpacing: 0),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                for (final f in p.points)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle_rounded, size: 19, color: c.primary),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(f, style: MBText.body.copyWith(color: _texteDoux)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: widget.onChoisir,
                  style: p.nom == 'premium'
                      ? null
                      : FilledButton.styleFrom(
                          backgroundColor: c.primaryBg,
                          foregroundColor: c.primaryDark,
                          side: BorderSide(color: c.primaryBorder),
                        ),
                  child: Text(
                    p.prix == 0 ? 'Commencer gratuitement' : 'Choisir ce plan',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Bascule « Au mois / À l'année », avec les mois offerts.
class _ChoixPeriode extends StatelessWidget {
  final bool annee;
  final int moisOfferts;
  final ValueChanged<bool> onChange;
  const _ChoixPeriode({required this.annee, required this.moisOfferts, required this.onChange});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _filet),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          Expanded(child: _option(context, 'Au mois', null, false)),
          const SizedBox(width: 4),
          Expanded(
            child: _option(
              context,
              'À l\'année',
              moisOfferts > 0 ? '$moisOfferts mois offerts' : null,
              true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _option(BuildContext context, String titre, String? note, bool valeur) {
    final actif = annee == valeur;
    return Semantics(
      button: true,
      selected: actif,
      child: Material(
        color: actif ? context.mb.primaryDark : Colors.transparent,
        borderRadius: BorderRadius.circular(23),
        child: InkWell(
          borderRadius: BorderRadius.circular(23),
          onTap: () => onChange(valeur),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 50),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    titre,
                    textAlign: TextAlign.center,
                    style: MBText.title.copyWith(color: actif ? Colors.white : _texteDoux),
                  ),
                  if (note != null)
                    Text(
                      note,
                      textAlign: TextAlign.center,
                      style: MBText.bodySmall.copyWith(
                        color: actif ? MBColors.terreClaire : MBColors.terre,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Questions ──────────────────────────────────────────────────────────

class LandingFaq extends StatelessWidget {
  const LandingFaq({super.key});

  static const _questions = [
    (
      'Qu\'est-ce que Mam Buudu\u00A0?',
      'Mam Buudu est une plateforme de généalogie familiale qui vous permet de construire '
          'l\'arbre de votre famille, de partager des stories et souvenirs et de suivre les '
          'événements marquants, depuis un ordinateur ou un téléphone.',
    ),
    (
      'Combien de membres puis-je ajouter gratuitement\u00A0?',
      'Le plan Gratuit permet de créer un arbre jusqu\'à 50 membres, avec l\'ensemble des '
          'fonctionnalités de base (stories, export, notifications d\'anniversaires).',
    ),
    (
      'Mes données familiales sont-elles privées\u00A0?',
      'Oui. L\'arbre de votre famille est privé par défaut et accessible uniquement aux '
          'membres que vous invitez. Vous gérez qui peut voir et modifier chaque information.',
    ),
    (
      'Puis-je inviter les membres de ma famille\u00A0?',
      'Oui, chaque famille dispose d\'un code unique à partager. Les membres invités '
          'rejoignent l\'espace famille avec leur propre compte et un rôle adapté '
          '(gestionnaire ou membre).',
    ),
    (
      'Puis-je changer de plan à tout moment\u00A0?',
      'Oui, vous pouvez passer à un plan supérieur dès que votre famille grandit, '
          'directement depuis votre espace administrateur.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return _Section(
      surtitre: 'FAQ',
      titre: 'Vos questions',
      children: [
        for (var i = 0; i < _questions.length; i++)
          Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              initiallyExpanded: i == 0,
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 18),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              iconColor: c.primary,
              collapsedIconColor: c.primary,
              shape: const Border(bottom: BorderSide(color: _filet)),
              collapsedShape: const Border(bottom: BorderSide(color: _filet)),
              title: Text(_questions[i].$1, style: MBText.h3.copyWith(fontSize: 15)),
              children: [Text(_questions[i].$2, style: MBText.body.copyWith(color: _texteDoux))],
            ),
          ),
      ],
    );
  }
}

// ── Appel final ────────────────────────────────────────────────────────

class LandingAppelFinal extends StatelessWidget {
  final VoidCallback onCreer;
  final VoidCallback onSeConnecter;
  const LandingAppelFinal({super.key, required this.onCreer, required this.onSeConnecter});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: _FondVillage(voile: 0.5)),
        Padding(
          padding: EdgeInsets.fromLTRB(
            MBSpace.xl,
            72,
            MBSpace.xl,
            MediaQuery.paddingOf(context).bottom + 200,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _largeurMax),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text.rich(
                      const TextSpan(
                        text: 'Commencez par un nom. ',
                        children: [
                          TextSpan(
                            text: 'La famille fera le reste.',
                            style: TextStyle(color: MBColors.terreClaire),
                          ),
                        ],
                      ),
                      style: _titre.copyWith(fontSize: 30, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Vous, un parent, un grand-parent : la première fiche se remplit même '
                    'sans date de naissance.',
                    style: MBText.body.copyWith(
                      fontSize: 15,
                      height: 1.6,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ),
                  const SizedBox(height: 28),
                  _Boutons(onCreer: onCreer, onSeConnecter: onSeConnecter),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
