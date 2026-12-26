import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/mb_theme.dart';

/// Écran de bienvenue avant connexion : un village au couchant, la promesse
/// et les deux entrées (créer un arbre, rejoindre sa famille), puis ce que
/// l'app permet de garder.
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.bgApp,
        body: ListView(
          padding: EdgeInsets.zero,
          children: const [_Hero(), _Atouts()],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final ecran = MediaQuery.of(context);
    // Place laissée à la scène entre le texte et les boutons ; réduite sur les
    // petits écrans pour que les boutons restent visibles sans défiler.
    final place = (ecran.size.height - 620).clamp(40.0, 230.0);
    return Container(
      // Presque tout l'écran : le début de la suite dépasse et invite à défiler.
      constraints: BoxConstraints(minHeight: ecran.size.height * 0.92),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.night, c.primaryDark],
        ),
      ),
      child: Stack(
        children: [
          // Le sol s'arrête au-dessus des boutons, pour ne pas cacher la famille.
          Positioned.fill(
            bottom: 130,
            child: SvgPicture.asset(
              'assets/images/accueil/scene_village.svg',
              fit: BoxFit.cover,
              alignment: const Alignment(0.5, 1),
              excludeFromSemantics: true,
            ),
          ),
          // Voile : garde le texte lisible par-dessus l'arbre.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.38, 0.6],
                  colors: [
                    c.night.withValues(alpha: 0.94),
                    c.night.withValues(alpha: 0.80),
                    // Petit écran : le texte descend jusque devant le soleil.
                    c.night.withValues(alpha: place < 100 ? 0.62 : 0.0),
                  ],
                ),
              ),
            ),
          ),
          // Fondu du sol vers la zone des boutons.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 210,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.36],
                  colors: [c.night.withValues(alpha: 0), c.night],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              MBSpace.xl,
              ecran.padding.top + MBSpace.lg,
              MBSpace.xl,
              MBSpace.xl,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: ecran.size.height * 0.92 - ecran.padding.top - 40,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SvgPicture.asset(
                            'assets/images/logo_blanc.svg',
                            width: 36,
                            height: 36,
                            excludeFromSemantics: true,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Mam Buudu',
                            style: MBText.h2.copyWith(color: Colors.white),
                          ),
                        ],
                      ),
                      SizedBox(height: ecran.size.height < 640 ? 20 : 36),
                      Text.rich(
                        TextSpan(
                          text: 'L\'histoire de votre famille, ',
                          children: const [
                            TextSpan(
                              text: 'racontée par les siens',
                              style: TextStyle(color: MBColors.terreClaire),
                            ),
                          ],
                        ),
                        style: MBText.display.copyWith(
                          fontSize: 34,
                          height: 1.15,
                          letterSpacing: -1,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: MBSpace.md),
                      Text(
                        'L\'arbre, les photos et la voix des aînés, réunis dans un espace '
                        'réservé à votre famille.',
                        style: MBText.body.copyWith(
                          fontSize: 15,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: place),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            onPressed: () =>
                                Navigator.of(context).pushNamed('/register'),
                            style: FilledButton.styleFrom(
                              backgroundColor: MBColors.terreClaire,
                              foregroundColor: const Color(0xFF3B1D08),
                              minimumSize: const Size(64, 52),
                            ),
                            icon: const Icon(Icons.park_rounded),
                            label: const Text('Créer l\'arbre de ma famille'),
                          ),
                          const SizedBox(height: MBSpace.md),
                          OutlinedButton.icon(
                            onPressed: () =>
                                Navigator.of(context).pushNamed('/login'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.08,
                              ),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                              minimumSize: const Size(64, 52),
                            ),
                            icon: const Icon(Icons.key_rounded),
                            label: const Text('J\'ai déjà un code famille'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Atouts extends StatelessWidget {
  const _Atouts();

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        MBSpace.xl,
        MBSpace.xxl,
        MBSpace.xl,
        MediaQuery.paddingOf(context).bottom + MBSpace.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ce que vous gardez ici', style: MBText.h1),
          const SizedBox(height: MBSpace.lg),
          const _Atout(
            image: 'membres',
            titre: 'Toute la parenté',
            texte:
                'Plusieurs mariages, dates inconnues, familles nombreuses : '
                'l\'arbre s\'adapte à la vôtre.',
          ),
          const _Atout(
            image: 'souvenirs',
            titre: 'La voix des aînés',
            texte:
                'Enregistrez leurs récits et leurs souvenirs avant qu\'ils ne se perdent.',
          ),
          const _Atout(
            image: 'evenements',
            titre: 'Les grands moments',
            texte: 'Naissances, mariages, réussites : la frise de la famille.',
          ),
          const SizedBox(height: MBSpace.md),
          Text(
            '« Celui qui ne sait pas d\'où il vient ne sait pas où il va. »',
            style: MBText.h3.copyWith(color: MBColors.terre),
          ),
          const SizedBox(height: MBSpace.xl),
          Row(
            children: [
              Icon(Icons.lock_outline_rounded, size: 16, color: c.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Privé, réservé à votre famille',
                  style: MBText.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Atout extends StatelessWidget {
  final String image;
  final String titre;
  final String texte;

  const _Atout({required this.image, required this.titre, required this.texte});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: MBSpace.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 72,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.mb.bgMuted,
              borderRadius: BorderRadius.circular(MBRadius.lg),
            ),
            child: SvgPicture.asset(
              'assets/images/accueil/$image.svg',
              width: 58,
              height: 48,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: MBSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titre, style: MBText.h3),
                Text(texte, style: MBText.bodySmall.copyWith(fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
