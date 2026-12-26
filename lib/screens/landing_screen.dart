import 'package:flutter/material.dart';
import '../theme/mb_theme.dart';
import '../widgets/mb/mb_components.dart';

/// Écran de bienvenue avant connexion (maquette « Onboarding ») :
/// logo, promesse, illustration, trois atouts, puis les deux entrées
/// (créer un arbre, rejoindre sa famille).
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(MBSpace.xl, MBSpace.lg, MBSpace.xl, MBSpace.xl),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: MBPill(label: 'ESPACE FAMILIAL', icon: Icons.spa_outlined, dense: true),
            ),
            const SizedBox(height: MBSpace.lg),
            const Center(child: MBLogo(size: 96)),
            const SizedBox(height: MBSpace.md),
            Text(
              'Mam Buudu',
              style: MBText.display.copyWith(fontSize: 32),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'Honorez vos racines.\nRacontez votre histoire.',
              style: MBText.h3.copyWith(color: c.primary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: MBSpace.xl),
            _Illustration(),
            const SizedBox(height: MBSpace.lg),
            const _Atout(
              icon: Icons.account_tree_rounded,
              titre: 'Arbre interactif',
              texte: 'Les branches et les racines de la famille, génération après génération.',
            ),
            const SizedBox(height: MBSpace.sm),
            const _Atout(
              icon: Icons.mic_none_rounded,
              titre: 'Récits des aînés',
              texte: 'Enregistrez leur voix et leurs souvenirs avant qu\'ils ne se perdent.',
              terre: true,
            ),
            const SizedBox(height: MBSpace.sm),
            const _Atout(
              icon: Icons.celebration_outlined,
              titre: 'Grands moments',
              texte: 'Naissances, mariages, réussites : la frise de la famille.',
              terre: true,
            ),
            const SizedBox(height: MBSpace.xl),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pushNamed('/register'),
              icon: const Icon(Icons.park_outlined),
              label: const Text('Créer l\'arbre de ma famille'),
            ),
            const SizedBox(height: MBSpace.md),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pushNamed('/login'),
              style: OutlinedButton.styleFrom(
                foregroundColor: MBColors.terre,
                backgroundColor: MBColors.terreSoft,
                side: const BorderSide(color: MBColors.terreBg),
              ),
              icon: const Icon(Icons.key_rounded),
              label: const Text('J\'ai déjà un code famille'),
            ),
            const SizedBox(height: MBSpace.xl),
            Container(
              padding: const EdgeInsets.all(MBSpace.lg),
              decoration: BoxDecoration(
                color: MBColors.terreSoft,
                borderRadius: BorderRadius.circular(MBRadius.card),
              ),
              child: Row(
                children: [
                  const Icon(Icons.format_quote_rounded, color: MBColors.terre, size: 32),
                  const SizedBox(width: MBSpace.md),
                  Expanded(
                    child: Text(
                      'Celui qui ne sait pas d\'où il vient ne sait pas où il va.',
                      style: MBText.body.copyWith(fontStyle: FontStyle.italic),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: MBSpace.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline_rounded, size: 14, color: MBColors.textSecondary),
                const SizedBox(width: 6),
                Text('Privé, réservé à votre famille', style: MBText.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte d'illustration : pas de photo embarquée, un dégradé de la
/// palette avec l'arbre en filigrane.
class _Illustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return MBCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(MBRadius.card)),
            child: Container(
              height: 150,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [c.primary, c.primaryDark, c.night],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -20,
                    bottom: -30,
                    child: Icon(
                      Icons.park_rounded,
                      size: 180,
                      color: Colors.white.withValues(alpha: 0.10),
                    ),
                  ),
                  Positioned(
                    left: 24,
                    top: 28,
                    child: Icon(
                      Icons.account_tree_rounded,
                      size: 56,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    bottom: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(MBRadius.full),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.home_work_outlined, size: 14, color: Colors.white),
                          const SizedBox(width: 6),
                          Text(
                            'La maison de la lignée',
                            style: MBText.label.copyWith(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(MBSpace.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: MBColors.terreSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.eco_outlined, color: MBColors.terre, size: 20),
                ),
                const SizedBox(width: MBSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gardez les souvenirs, l\'histoire orale et la lignée de votre famille '
                        'en un seul lieu.',
                        style: MBText.body,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'LA MÉMOIRE VIVANTE DU CLAN',
                        style: MBText.overline.copyWith(color: MBColors.terre),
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

class _Atout extends StatelessWidget {
  final IconData icon;
  final String titre;
  final String texte;
  final bool terre;

  const _Atout({required this.icon, required this.titre, required this.texte, this.terre = false});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Container(
      padding: const EdgeInsets.all(MBSpace.md),
      decoration: BoxDecoration(
        color: MBColors.surface,
        borderRadius: BorderRadius.circular(MBRadius.lg),
        border: Border.all(color: MBColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: terre ? MBColors.terreSoft : c.primaryBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: terre ? MBColors.terre : c.primary, size: 22),
          ),
          const SizedBox(width: MBSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titre, style: MBText.h3),
                Text(texte, style: MBText.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
