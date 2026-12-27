import 'package:flutter/material.dart';

import '../database/filiation_repository.dart';
import '../database/personne_repository.dart';
import '../database/union_repository.dart';
import '../models/date_partielle.dart';
import '../models/personne.dart';
import '../models/union.dart';
import '../services/api_service.dart';
import '../services/arbre_service.dart';
import '../theme/mb_theme.dart';
import '../utils/personne_ui.dart';
import '../widgets/mb/mb_components.dart';
import 'ajout_enfant_screen.dart';
import 'person_album_screen.dart';
import 'person_form_screen.dart';
import 'union_form_screen.dart';

/// Fiche d'un membre (maquette « Member Profile ») : en-tête avec photo,
/// actions rapides, biographie, famille proche, unions et repères de vie.
class PersonDetailScreen extends StatefulWidget {
  final String personneId;

  const PersonDetailScreen({super.key, required this.personneId});

  @override
  State<PersonDetailScreen> createState() => _PersonDetailScreenState();
}

class _PersonDetailScreenState extends State<PersonDetailScreen> {
  final PersonneRepository _personneRepo = PersonneRepository();
  final UnionRepository _unionRepo = UnionRepository();
  final FiliationRepository _filiationRepo = FiliationRepository();

  Personne? _personne;
  List<Union> _unions = [];
  List<Personne> _enfants = [];
  List<Personne> _parents = [];
  List<Personne> _freres = [];
  final Map<String, List<Personne>> _conjointsParUnion = {};
  bool _isLoading = true;
  bool _canEdit = false;

  @override
  void initState() {
    super.initState();
    _loadPersonne();
    ApiService.userCanEdit().then((v) {
      if (mounted) setState(() => _canEdit = v);
    });
  }

  @override
  void didUpdateWidget(PersonDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.personneId != widget.personneId) _loadPersonne();
  }

  Future<void> _loadPersonne() async {
    setState(() => _isLoading = true);
    try {
      final personne = await _personneRepo.getById(widget.personneId);
      _personne = personne;
      if (personne != null) {
        await _loadUnions();
        await _loadEnfants();
        await _loadParents();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur lors du chargement : $e')));
      }
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadUnions() async {
    if (_personne == null) return;
    final unions = await _unionRepo.getByPersonneId(_personne!.id);
    _conjointsParUnion.clear();
    for (final u in unions) {
      final participants = await _unionRepo.getParticipants(u.id);
      _conjointsParUnion[u.id] = participants.where((p) => p.id != _personne!.id).toList();
    }
    if (mounted) setState(() => _unions = unions);
  }

  Future<void> _loadEnfants() async {
    if (_personne == null) return;
    final vus = <String>{};
    final enfants = <Personne>[];
    for (final union in _unions) {
      for (final e in await _filiationRepo.getEnfantsByUnionId(union.id)) {
        if (vus.add(e.id)) enfants.add(e);
      }
    }
    enfants.sort(
      (a, b) => (a.dateNaissance?.annee ?? 9999).compareTo(b.dateNaissance?.annee ?? 9999),
    );
    if (mounted) setState(() => _enfants = enfants);
  }

  /// Parents et frères/sœurs : l'union dont la personne est l'enfant.
  Future<void> _loadParents() async {
    final id = _personne!.id;
    final toutes = await _unionRepo.getAll();
    final parents = <Personne>[];
    final freres = <Personne>[];
    for (final u in toutes.where((u) => u.enfantIds.contains(id))) {
      parents.addAll(await _unionRepo.getParticipants(u.id));
      for (final e in await _filiationRepo.getEnfantsByUnionId(u.id)) {
        if (e.id != id && freres.every((f) => f.id != e.id)) freres.add(e);
      }
    }
    if (mounted) {
      setState(() {
        _parents = parents;
        _freres = freres;
      });
    }
  }

  void _ouvrir(Personne p) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => PersonDetailScreen(personneId: p.id)),
  ).then((_) => _loadPersonne());

  void _album() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) =>
          PersonAlbumScreen(personneId: _personne!.id, personneNom: _personne!.nomComplet),
    ),
  );

  // ── Build ────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _personne == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final p = _personne;
    if (p == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Fiche membre')),
        body: const Center(
          child: MBEmptyState(
            icon: Icons.person_off_outlined,
            title: 'Membre introuvable',
            message: 'Cette personne a peut-être été supprimée.',
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fiche membre'),
        actions: [
          if (_canEdit)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (v) => v == 'edit' ? _editPersonne() : _deletePersonne(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Modifier')),
                PopupMenuItem(
                  value: 'delete',
                  child: Text('Supprimer', style: TextStyle(color: MBColors.error)),
                ),
              ],
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadPersonne,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, 4, MBSpace.page, 32),
          children: [
            _buildHero(p),
            const SizedBox(height: MBSpace.xl),
            if ((p.biographie ?? '').isNotEmpty || (p.notes ?? '').isNotEmpty) ...[
              _titre('Biographie', MBColors.terre),
              _buildBiographie(p),
              const SizedBox(height: MBSpace.xl),
            ],
            _titre('Famille proche', context.mb.primary),
            _buildFamille(),
            const SizedBox(height: MBSpace.xl),
            _titre(
              'Unions',
              MBColors.pink,
              action: _canEdit ? 'Ajouter' : null,
              onAction: _addUnion,
            ),
            _buildUnions(),
            const SizedBox(height: MBSpace.xl),
            _titre('Repères de vie', context.mb.primaryDark),
            _buildReperes(p),
          ],
        ),
      ),
    );
  }

  Widget _titre(String t, Color accent, {String? action, VoidCallback? onAction}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(t, style: MBText.h2)),
        if (action != null)
          TextButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(action),
          ),
      ],
    ),
  );

  Widget _buildHero(Personne p) {
    final c = context.mb;
    final vivant = PersonneUi.estVivant(p);
    final naissance = [
      if (p.dateNaissance != null)
        'Né${p.sexe == 'F' ? 'e' : ''} ${_quand(p.dateNaissance!)}',
      if ((p.lieuNaissance ?? '').isNotEmpty) p.lieuNaissance!,
    ].join(' · ');
    final deces = [
      if (p.dateDeces != null)
        'Décédé${p.sexe == 'F' ? 'e' : ''} ${_quand(p.dateDeces!)}',
      if ((p.lieuDeces ?? '').isNotEmpty) p.lieuDeces!,
    ].join(' · ');

    return MBCard(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      radius: BorderRadius.circular(MBRadius.hero),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [c.bgMuted, Colors.white],
      ),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              MBAvatar(
                initials: PersonneUi.initiales(p),
                photo: PersonneUi.photo(p),
                size: 112,
                ring: true,
                ringColor: vivant ? c.primary : MBColors.textMuted,
              ),
              if (_canEdit)
                Positioned(
                  right: 0,
                  bottom: 4,
                  child: Material(
                    color: c.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _editPersonne,
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(Icons.edit_rounded, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(p.nomComplet, textAlign: TextAlign.center, style: MBText.display),
          if ((p.nomUsage ?? '').isNotEmpty &&
              (p.nomNaissance ?? '').isNotEmpty &&
              p.nomUsage != p.nomNaissance)
            Text('née ${p.nomNaissance}', style: MBText.bodySmall),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              MBPill(
                label: vivant
                    ? (p.sexe == 'F' ? 'Vivante' : 'Vivant')
                    : (p.sexe == 'F' ? 'Décédée' : 'Décédé'),
                icon: vivant ? Icons.favorite_rounded : Icons.local_florist_outlined,
                color: vivant ? c.primaryDark : MBColors.textSecondary,
                background: vivant ? c.bgMuted : MBColors.bgNeutral,
                dense: true,
              ),
              if (PersonneUi.dates(p) != null)
                MBPill(
                  label: PersonneUi.dates(p)!,
                  color: MBColors.terre,
                  background: MBColors.terreBg,
                  dense: true,
                ),
            ],
          ),
          if (naissance.isNotEmpty) ...[
            const SizedBox(height: 10),
            _ligne(Icons.cake_outlined, naissance),
          ],
          if (deces.isNotEmpty) ...[
            const SizedBox(height: 4),
            _ligne(Icons.local_florist_outlined, deces),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              _Action(icon: Icons.photo_library_outlined, label: 'Album', onTap: _album),
              const SizedBox(width: 8),
              _Action(
                icon: Icons.account_tree_outlined,
                label: 'Arbre',
                onTap: () => Navigator.pushNamed(context, '/tree', arguments: p.id),
              ),
              if (_canEdit) ...[
                const SizedBox(width: 8),
                _Action(icon: Icons.favorite_border_rounded, label: 'Union', onTap: _addUnion),
                const SizedBox(width: 8),
                _Action(
                  icon: Icons.child_friendly_outlined,
                  label: 'Enfant',
                  onTap: _addChildToAnyUnion,
                  plein: true,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _quand(DatePartielle d) =>
      '${d.jour != null && d.mois != null ? 'le' : 'en'} ${d.toDisplayString()}';

  Widget _ligne(IconData icon, String texte) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, size: 15, color: MBColors.textSecondary),
      const SizedBox(width: 6),
      Flexible(
        child: Text(texte, textAlign: TextAlign.center, style: MBText.bodySmall),
      ),
    ],
  );

  Widget _buildBiographie(Personne p) => MBCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((p.biographie ?? '').isNotEmpty) Text(p.biographie!, style: MBText.body),
        if ((p.notes ?? '').isNotEmpty) ...[
          if ((p.biographie ?? '').isNotEmpty) const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: MBColors.terreSoft,
              borderRadius: BorderRadius.circular(MBRadius.lg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('NOTES', style: MBText.overline.copyWith(color: MBColors.terre)),
                const SizedBox(height: 4),
                Text(p.notes!, style: MBText.body),
              ],
            ),
          ),
        ],
      ],
    ),
  );

  Widget _buildFamille() {
    final c = context.mb;
    final conjoints = <Personne>[];
    for (final l in _conjointsParUnion.values) {
      for (final p in l) {
        if (conjoints.every((x) => x.id != p.id)) conjoints.add(p);
      }
    }
    Widget chiffre(String v, String l, Color col) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(MBRadius.lg),
          boxShadow: MBShadow.xs,
        ),
        child: Column(
          children: [
            Text(v, style: MBText.h1.copyWith(color: col, height: 1.1)),
            Text(l, style: MBText.bodySmall.copyWith(fontSize: 11)),
          ],
        ),
      ),
    );

    final groupes = <(String, List<Personne>)>[
      ('Parents', _parents),
      (conjoints.length > 1 ? 'Conjoints' : 'Conjoint(e)', conjoints),
      ('Enfants', _enfants),
      ('Frères et sœurs', _freres),
    ].where((g) => g.$2.isNotEmpty).toList();

    return Column(
      children: [
        Row(
          children: [
            chiffre('${_parents.length}', 'Parents', c.primaryDark),
            const SizedBox(width: 8),
            chiffre('${conjoints.length}', 'Conjoints', MBColors.pink),
            const SizedBox(width: 8),
            chiffre('${_enfants.length}', 'Enfants', MBColors.terre),
          ],
        ),
        const SizedBox(height: 12),
        if (groupes.isEmpty)
          MBCard(
            child: Text(
              'Aucun lien familial enregistré. Ajoutez une union pour relier '
              'cette personne à son conjoint et à ses enfants.',
              style: MBText.bodySmall,
            ),
          )
        else
          MBCard(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < groupes.length; i++) ...[
                  if (i > 0) const Divider(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      groupes[i].$1.toUpperCase(),
                      style: MBText.overline.copyWith(color: MBColors.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 92,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: groupes[i].$2.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 14),
                      itemBuilder: (_, j) {
                        final m = groupes[i].$2[j];
                        return InkWell(
                          onTap: () => _ouvrir(m),
                          borderRadius: BorderRadius.circular(MBRadius.lg),
                          child: SizedBox(
                            width: 68,
                            child: Column(
                              children: [
                                MBAvatar(
                                  initials: PersonneUi.initiales(m),
                                  photo: PersonneUi.photo(m),
                                  size: 52,
                                  ring: true,
                                  ringColor: PersonneUi.estVivant(m)
                                      ? c.primaryLight
                                      : MBColors.border,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  PersonneUi.prenom(m),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: MBText.label,
                                ),
                                Text(
                                  m.dateNaissance != null ? '${m.dateNaissance!.annee}' : '—',
                                  style: MBText.bodySmall.copyWith(fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildUnions() {
    if (_unions.isEmpty) {
      return MBCard(
        child: Row(
          children: [
            const Icon(Icons.favorite_border_rounded, color: MBColors.pink),
            const SizedBox(width: 12),
            Expanded(child: Text('Aucune union enregistrée.', style: MBText.bodySmall)),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final u in _unions) ...[
          _UnionCard(
            union: u,
            type: _getUnionTypeDisplay(u.type ?? ''),
            conjoints: _conjointsParUnion[u.id] ?? const [],
            canEdit: _canEdit,
            onAddChild: () => _addChildToUnion(u),
            onOpen: _ouvrir,
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  /// Frise verticale : naissance, unions, naissances des enfants, décès.
  Widget _buildReperes(Personne p) {
    final reperes = <(int?, String, String, IconData, Color)>[];
    final c = context.mb;
    reperes.add((
      p.dateNaissance?.annee,
      'Naissance',
      [
        if (p.dateNaissance != null) p.dateNaissance!.toDisplayString(),
        if ((p.lieuNaissance ?? '').isNotEmpty) p.lieuNaissance!,
      ].join(' · ').ifEmpty('Date et lieu inconnus'),
      Icons.cake_outlined,
      c.primary,
    ));
    for (final u in _unions) {
      final conj = (_conjointsParUnion[u.id] ?? const []).map((x) => x.nomComplet).join(', ');
      reperes.add((
        u.dateDebut?.annee,
        _getUnionTypeDisplay(u.type ?? 'Union'),
        [
          if (conj.isNotEmpty) 'avec $conj',
          if ((u.lieuDebut ?? '').isNotEmpty) u.lieuDebut!,
        ].join(' · ').ifEmpty('Union'),
        Icons.favorite_rounded,
        MBColors.pink,
      ));
    }
    for (final e in _enfants) {
      reperes.add((
        e.dateNaissance?.annee,
        'Naissance ${PersonneUi.de(PersonneUi.prenom(e))}',
        e.lieuNaissance ?? '',
        Icons.child_friendly_outlined,
        MBColors.terre,
      ));
    }
    if (p.dateDeces != null || !PersonneUi.estVivant(p)) {
      reperes.add((
        p.dateDeces?.annee,
        'Décès',
        [
          if (p.dateDeces != null) p.dateDeces!.toDisplayString(),
          if ((p.lieuDeces ?? '').isNotEmpty) p.lieuDeces!,
        ].join(' · '),
        Icons.local_florist_outlined,
        MBColors.textSecondary,
      ));
    }
    // Les repères datés dans l'ordre, les non datés gardent leur place logique.
    final dates = reperes.where((r) => r.$1 != null).toList()
      ..sort((a, b) => a.$1!.compareTo(b.$1!));
    final ordonnes = [...dates, ...reperes.where((r) => r.$1 == null)];

    return Column(
      children: [
        for (var i = 0; i < ordonnes.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 36,
                  child: Column(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: ordonnes[i].$5.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(ordonnes[i].$4, size: 16, color: ordonnes[i].$5),
                      ),
                      if (i < ordonnes.length - 1)
                        Expanded(child: Container(width: 2, color: MBColors.border)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: MBCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ordonnes[i].$1?.toString() ?? 'Date inconnue',
                            style: MBText.label.copyWith(color: ordonnes[i].$5),
                          ),
                          Text(ordonnes[i].$2, style: MBText.title),
                          if (ordonnes[i].$3.isNotEmpty)
                            Text(ordonnes[i].$3, style: MBText.bodySmall),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _getUnionTypeDisplay(String type) {
    switch (type) {
      case 'mariage':
        return 'Mariage';
      case 'pacs':
        return 'PACS';
      case 'union_libre':
        return 'Union libre';
      case 'adoption':
        return 'Adoption';
      case 'polygamie':
        return 'Polygamie';
      case '':
        return 'Union';
      default:
        return type;
    }
  }

  Future<void> _addUnion() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => UnionFormScreen(personneIdInitiale: _personne!.id)),
    );

    if (result == true) {
      await _loadUnions();
      await _loadEnfants(); // Recharger les enfants au cas où
    } else {}
  }

  Future<void> _addChildToUnion(Union union) async {
    // Récupérer les participants de l'union
    final participants = await _unionRepo.getParticipants(union.id);

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AjoutEnfantScreen(unionId: union.id, parents: participants),
      ),
    );

    if (result == true) {
      _loadEnfants();
    }
  }

  Future<void> _addChildToAnyUnion() async {
    if (_unions.isEmpty) {
      // Si aucune union, proposer d'en créer une première
      final createUnion = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Aucune union disponible'),
          content: const Text(
            'Vous devez créer une union avant d\'ajouter un enfant. Voulez-vous créer une union maintenant ?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Créer une union'),
            ),
          ],
        ),
      );

      if (createUnion == true) {
        _addUnion();
      }
      return;
    }

    // Si une seule union, ajouter directement
    if (_unions.length == 1) {
      await _addChildToUnion(_unions.first);
      return;
    }

    // Si plusieurs unions, demander laquelle choisir
    final selectedUnion = await showDialog<Union>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choisir une union'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: _unions
              .map(
                (union) => RadioListTile<Union>(
                  title: Text(
                    '${_getUnionTypeDisplay(union.type ?? '')} - ${union.dateDebut?.toString() ?? 'Date inconnue'}',
                  ),
                  value: union,
                  groupValue: null,
                  onChanged: (value) {
                    Navigator.pop(context, value);
                  },
                ),
              )
              .toList(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        ],
      ),
    );

    if (selectedUnion != null) {
      await _addChildToUnion(selectedUnion);
    }
  }

  Future<void> _editPersonne() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PersonFormScreen(personne: _personne)),
    );

    // Le formulaire renvoie l'id enregistré (ou null si annulé).
    if (result != null) _loadPersonne();
  }

  Future<void> _deletePersonne() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: Text(
          'Êtes-vous sûr de vouloir supprimer ${_personne!.nomComplet} ? Cette action est irréversible.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final id = _personne!.id;
      try {
        await ArbreService().supprimerPersonne(id);
        if (mounted) {
          Navigator.pop(context, true);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erreur lors de la suppression: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// Bouton carré de l'en-tête (maquette : Appeler · Message · Mémoire…).
class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool plein;
  const _Action({required this.icon, required this.label, required this.onTap, this.plein = false});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final fg = plein ? Colors.white : c.primaryDark;
    return Expanded(
      child: Material(
        color: plein ? c.primary : c.bgMuted,
        borderRadius: BorderRadius.circular(MBRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(MBRadius.lg),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                Icon(icon, color: fg, size: 22),
                const SizedBox(height: 4),
                Text(label, style: MBText.label.copyWith(color: fg, fontSize: 11)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UnionCard extends StatelessWidget {
  final Union union;
  final String type;
  final List<Personne> conjoints;
  final bool canEdit;
  final VoidCallback onAddChild;
  final void Function(Personne) onOpen;

  const _UnionCard({
    required this.union,
    required this.type,
    required this.conjoints,
    required this.canEdit,
    required this.onAddChild,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final details = [
      if (union.dateDebut != null) union.dateDebut!.toDisplayString(),
      if ((union.lieuDebut ?? '').isNotEmpty) union.lieuDebut!,
    ].join(' · ');
    return MBCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MBPill(
                label: type,
                icon: Icons.favorite_rounded,
                color: MBColors.pink,
                background: MBColors.pinkBg,
                dense: true,
              ),
              const Spacer(),
              if (union.estEnCours) MBPill(label: 'En cours', dense: true, color: c.primaryDark),
            ],
          ),
          const SizedBox(height: 10),
          for (final cj in conjoints)
            InkWell(
              onTap: () => onOpen(cj),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    MBAvatar(
                      initials: PersonneUi.initiales(cj),
                      photo: PersonneUi.photo(cj),
                      size: 40,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(cj.nomComplet, style: MBText.title),
                          Text(PersonneUi.dates(cj) ?? 'Date inconnue', style: MBText.bodySmall),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: MBColors.textMuted),
                  ],
                ),
              ),
            ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(details, style: MBText.bodySmall),
          ],
          if (canEdit) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onAddChild,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text('Ajouter un enfant (${union.enfantIds.length})'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
