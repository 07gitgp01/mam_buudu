import 'package:flutter/material.dart';
import '../database/personne_repository.dart';
import '../database/union_repository.dart';
import '../models/personne.dart';
import '../services/arbre_service.dart';
import '../services/notification_service.dart';
import '../theme/mb_theme.dart';
import '../utils/personne_ui.dart';
import '../widgets/mb/choix_personne.dart';
import '../widgets/mb/mb_components.dart';
import 'person_form_screen.dart';

/// Ajout d'un enfant à une union : soit une nouvelle personne, soit
/// quelqu'un qui est déjà dans l'arbre. Un seul geste par choix.
class AjoutEnfantScreen extends StatefulWidget {
  final String unionId;
  final List<Personne> parents;

  const AjoutEnfantScreen({super.key, required this.unionId, required this.parents});

  @override
  State<AjoutEnfantScreen> createState() => _AjoutEnfantScreenState();
}

class _AjoutEnfantScreenState extends State<AjoutEnfantScreen> {
  bool _enCours = false;

  Future<void> _lier(String enfantId) async {
    setState(() => _enCours = true);
    try {
      // En ligne d'abord : le lien part au serveur, puis le cache est mis à jour.
      await ArbreService().ajouterEnfant(widget.unionId, enfantId);
      NotificationService.showSuccess('Enfant ajouté');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _enCours = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ajout impossible : $e'), backgroundColor: MBColors.error),
      );
    }
  }

  Future<void> _nouvellePersonne() async {
    final id = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PersonFormScreen()),
    );
    if (id is String && mounted) await _lier(id);
  }

  Future<void> _personneExistante() async {
    final toutes = await PersonneRepository().getAll();
    final union = await UnionRepository().getById(widget.unionId);
    if (!mounted) return;
    final p = await choisirPersonne(
      context,
      personnes: toutes,
      titre: 'Choisir l\'enfant',
      sousTitre: 'Parmi les membres déjà dans l\'arbre.',
      exclure: {...widget.parents.map((p) => p.id), ...?union?.enfantIds},
    );
    if (p != null && mounted) await _lier(p.id);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: const Text('Ajouter un enfant')),
      body: AbsorbPointer(
        absorbing: _enCours,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, MBSpace.xxl),
          children: [
            _Parents(parents: widget.parents),
            const SizedBox(height: MBSpace.xl),
            Text('Qui est cet enfant ?', style: MBText.h2),
            const SizedBox(height: MBSpace.md),
            _Option(
              icon: Icons.person_add_alt_1_rounded,
              titre: 'Une nouvelle personne',
              texte: 'Remplissez sa fiche : le prénom suffit, la date est facultative.',
              principal: true,
              onTap: _nouvellePersonne,
            ),
            const SizedBox(height: MBSpace.md),
            _Option(
              icon: Icons.account_tree_outlined,
              titre: 'Quelqu\'un déjà dans l\'arbre',
              texte: 'Rattachez un membre existant à ces parents.',
              onTap: _personneExistante,
            ),
            if (_enCours) ...[
              const SizedBox(height: MBSpace.xl),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }
}

class _Parents extends StatelessWidget {
  final List<Personne> parents;
  const _Parents({required this.parents});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return MBCard(
      padding: const EdgeInsets.all(MBSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('PARENTS', style: MBText.overline.copyWith(color: c.primary)),
          const SizedBox(height: MBSpace.md),
          for (var i = 0; i < parents.length; i++) ...[
            if (i > 0) const SizedBox(height: MBSpace.sm),
            Row(
              children: [
                MBAvatar(
                  initials: PersonneUi.initiales(parents[i]),
                  photo: PersonneUi.photo(parents[i]),
                  size: 40,
                ),
                const SizedBox(width: MBSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(parents[i].nomComplet, style: MBText.title),
                      Text(
                        PersonneUi.dates(parents[i]) ?? 'Date inconnue',
                        style: MBText.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (parents.length == 1) ...[
            const SizedBox(height: MBSpace.sm),
            Text('Autre parent inconnu', style: MBText.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  final IconData icon;
  final String titre;
  final String texte;
  final bool principal;
  final VoidCallback onTap;

  const _Option({
    required this.icon,
    required this.titre,
    required this.texte,
    required this.onTap,
    this.principal = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return MBCard(
      onTap: onTap,
      border: principal ? Border.all(color: c.primaryBorder, width: 1.5) : null,
      padding: const EdgeInsets.all(MBSpace.lg),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: principal ? c.primary : c.bgMuted,
              borderRadius: BorderRadius.circular(MBRadius.md),
            ),
            child: Icon(icon, color: principal ? Colors.white : c.primary),
          ),
          const SizedBox(width: MBSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titre, style: MBText.h3),
                const SizedBox(height: 2),
                Text(texte, style: MBText.bodySmall),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.primary),
        ],
      ),
    );
  }
}
