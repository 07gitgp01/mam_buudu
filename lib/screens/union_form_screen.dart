import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/union.dart';
import '../models/personne.dart';
import '../models/date_partielle.dart';
import '../database/union_repository.dart';
import '../database/personne_repository.dart';
import '../theme/mb_theme.dart';
import '../utils/personne_ui.dart';
import '../widgets/date_partielle_picker.dart';
import '../widgets/mb/choix_personne.dart';
import '../widgets/mb/mb_components.dart';
import '../services/notification_service.dart';
import '../services/arbre_service.dart';
import '../services/api_service.dart';

/// Création ou modification d'une union (couple).
///
/// Mêmes types et mêmes règles que le web : une ou deux personnes
/// (l'autre parent peut être inconnu). Une polygamie s'enregistre comme
/// plusieurs unions d'une même personne.
class UnionFormScreen extends StatefulWidget {
  final String? personneIdInitiale;
  final Union? union;

  const UnionFormScreen({super.key, this.personneIdInitiale, this.union});

  @override
  State<UnionFormScreen> createState() => _UnionFormScreenState();
}

class _TypeUnion {
  final String valeur;
  final String libelle;
  final IconData icone;
  const _TypeUnion(this.valeur, this.libelle, this.icone);
}

class _UnionFormScreenState extends State<UnionFormScreen> {
  final _unionRepo = UnionRepository();
  final _personneRepo = PersonneRepository();

  late final TextEditingController _lieuDebutCtrl;
  late final TextEditingController _lieuFinCtrl;
  late final TextEditingController _notesCtrl;

  String _type = 'mariage';
  DatePartielle? _dateDebut;
  DatePartielle? _dateFin;
  bool _terminee = false;
  List<Personne> _toutes = [];
  List<Personne> _conjoints = [];
  bool _chargement = true;
  bool _enregistrement = false;

  static const _types = [
    _TypeUnion('mariage', 'Mariage', Icons.favorite_rounded),
    _TypeUnion('union_libre', 'Union libre', Icons.favorite_border_rounded),
    _TypeUnion('fiancailles', 'Fiançailles', Icons.diamond_outlined),
    _TypeUnion('pacs', 'PACS', Icons.handshake_outlined),
    _TypeUnion('polygamie', 'Polygamie', Icons.groups_2_outlined),
    _TypeUnion('adoption', 'Adoption', Icons.child_care_rounded),
  ];

  bool get _edition => widget.union != null;

  @override
  void initState() {
    super.initState();
    final u = widget.union;
    _lieuDebutCtrl = TextEditingController(text: u?.lieuDebut ?? '');
    _lieuFinCtrl = TextEditingController(text: u?.lieuFin ?? '');
    _notesCtrl = TextEditingController(text: u?.notes ?? '');
    _type = u?.type ?? 'mariage';
    _dateDebut = u?.dateDebut;
    _dateFin = u?.dateFin;
    _terminee = u?.dateFin != null || (u?.lieuFin?.isNotEmpty ?? false);
    _charger();
  }

  Future<void> _charger() async {
    try {
      final personnes = await _personneRepo.getAll();
      var conjoints = <Personne>[];
      if (_edition) {
        conjoints = await _unionRepo.getParticipants(widget.union!.id);
      } else if (widget.personneIdInitiale != null) {
        conjoints = personnes.where((p) => p.id == widget.personneIdInitiale).toList();
      }
      if (!mounted) return;
      setState(() {
        _toutes = personnes;
        _conjoints = conjoints;
        _chargement = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _chargement = false);
      _erreur('Impossible de charger les membres : $e');
    }
  }

  @override
  void dispose() {
    _lieuDebutCtrl.dispose();
    _lieuFinCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _erreur(String msg) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: MBColors.error));
  }

  Future<void> _ajouterConjoint() async {
    final p = await choisirPersonne(
      context,
      personnes: _toutes,
      titre: 'Choisir un conjoint',
      exclure: _conjoints.map((p) => p.id).toSet(),
    );
    if (p == null || !mounted) return;
    setState(() => _conjoints = [..._conjoints, p]);
  }

  String? _texte(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _enregistrer() async {
    FocusScope.of(context).unfocus();
    if (!await ApiService.userCanEdit()) {
      if (mounted) {
        _erreur('Seuls les gestionnaires et administrateurs peuvent modifier l\'arbre.');
      }
      return;
    }
    if (_conjoints.isEmpty) {
      _erreur('Choisissez au moins une personne.');
      return;
    }

    setState(() => _enregistrement = true);
    final union = Union(
      id: widget.union?.id ?? const Uuid().v4(),
      type: _type,
      dateDebut: _dateDebut,
      lieuDebut: _texte(_lieuDebutCtrl),
      dateFin: _terminee ? _dateFin : null,
      lieuFin: _terminee ? _texte(_lieuFinCtrl) : null,
      notes: _texte(_notesCtrl),
      parentIds: _conjoints.map((p) => p.id).toList(),
      // En modification, on garde les enfants déjà rattachés.
      enfantIds: widget.union?.enfantIds ?? const [],
    );
    try {
      if (_edition) {
        await ArbreService().modifierUnion(union);
        NotificationService.showSuccess('Union mise à jour');
      } else {
        await ArbreService().creerUnion(union);
        NotificationService.showSuccess('Union créée');
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _erreur('Enregistrement impossible : $e');
    } finally {
      if (mounted) setState(() => _enregistrement = false);
    }
  }

  Future<void> _supprimer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette union ?'),
        content: const Text(
          'Les personnes restent dans l\'arbre, mais le lien de couple est retiré. '
          'Cette action est définitive.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: MBColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ArbreService().supprimerUnion(widget.union!.id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _erreur('Suppression impossible : $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(
        title: Text(_edition ? 'Modifier l\'union' : 'Nouvelle union'),
        actions: [
          if (_edition)
            IconButton(
              onPressed: _supprimer,
              icon: const Icon(Icons.delete_outline_rounded, color: MBColors.error),
              tooltip: 'Supprimer',
            ),
        ],
      ),
      body: _chargement
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                MBSpace.page,
                MBSpace.sm,
                MBSpace.page,
                MBSpace.xxl,
              ),
              children: [
                _sectionCouple(c),
                const SizedBox(height: MBSpace.lg),
                _sectionType(c),
                const SizedBox(height: MBSpace.lg),
                MBFormSection(
                  icon: Icons.event_outlined,
                  title: 'Début',
                  subtitle: 'Tout est facultatif, même la date.',
                  children: [
                    DatePartiellePicker(
                      initialValue: _dateDebut,
                      hintText: 'Date de l\'union',
                      onChanged: (d) => setState(() => _dateDebut = d),
                    ),
                    const SizedBox(height: MBSpace.md),
                    TextFormField(
                      controller: _lieuDebutCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Lieu (facultatif)',
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: MBSpace.lg),
                MBFormSection(
                  icon: Icons.heart_broken_outlined,
                  title: 'Fin de l\'union',
                  subtitle: 'Divorce, séparation ou veuvage.',
                  trailing: Switch(
                    value: _terminee,
                    onChanged: (v) => setState(() => _terminee = v),
                  ),
                  children: _terminee
                      ? [
                          DatePartiellePicker(
                            initialValue: _dateFin,
                            hintText: 'Date de fin',
                            onChanged: (d) => setState(() => _dateFin = d),
                          ),
                          const SizedBox(height: MBSpace.md),
                          TextFormField(
                            controller: _lieuFinCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Lieu (facultatif)',
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                          ),
                        ]
                      : const [],
                ),
                const SizedBox(height: MBSpace.lg),
                MBFormSection(
                  icon: Icons.sticky_note_2_outlined,
                  title: 'Notes',
                  children: [
                    TextFormField(
                      controller: _notesCtrl,
                      minLines: 3,
                      maxLines: 6,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Comment ils se sont rencontrés, la cérémonie…',
                      ),
                    ),
                  ],
                ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.md, MBSpace.page, MBSpace.md),
          decoration: const BoxDecoration(
            color: MBColors.surface,
            border: Border(top: BorderSide(color: MBColors.borderLight)),
          ),
          child: FilledButton.icon(
            onPressed: _enregistrement || _chargement ? null : _enregistrer,
            icon: _enregistrement
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.check_rounded),
            label: Text(_edition ? 'Enregistrer' : 'Créer l\'union'),
          ),
        ),
      ),
    );
  }

  Widget _sectionCouple(MBThemeColors c) {
    return MBFormSection(
      icon: Icons.people_alt_outlined,
      title: 'Le couple',
      subtitle: 'Si un conjoint est inconnu, laissez sa place vide.',
      children: [
        for (var i = 0; i < 2; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const SizedBox(width: 22),
                  Icon(
                    Icons.favorite_rounded,
                    size: 16,
                    color: MBColors.pink.withValues(alpha: 0.7),
                  ),
                ],
              ),
            ),
          i < _conjoints.length ? _conjointRempli(c, _conjoints[i]) : _conjointVide(c, i),
        ],
      ],
    );
  }

  Widget _conjointRempli(MBThemeColors c, Personne p) {
    final verrouille = !_edition && p.id == widget.personneIdInitiale;
    return Container(
      padding: const EdgeInsets.all(MBSpace.md),
      decoration: BoxDecoration(color: c.bgMuted, borderRadius: BorderRadius.circular(MBRadius.lg)),
      child: Row(
        children: [
          MBAvatar(
            initials: PersonneUi.initiales(p),
            photo: PersonneUi.photo(p),
            size: 44,
            background: MBColors.surface,
          ),
          const SizedBox(width: MBSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.nomComplet, style: MBText.title),
                Text(PersonneUi.dates(p) ?? 'Date inconnue', style: MBText.bodySmall),
              ],
            ),
          ),
          if (!verrouille)
            IconButton(
              tooltip: 'Retirer',
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () => setState(() => _conjoints = [..._conjoints]..remove(p)),
            ),
        ],
      ),
    );
  }

  Widget _conjointVide(MBThemeColors c, int place) {
    return InkWell(
      onTap: _ajouterConjoint,
      borderRadius: BorderRadius.circular(MBRadius.lg),
      child: Container(
        padding: const EdgeInsets.all(MBSpace.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(MBRadius.lg),
          border: Border.all(color: c.primaryBorder, width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: c.primaryBg, shape: BoxShape.circle),
              child: Icon(Icons.person_add_alt_1_rounded, color: c.primary, size: 22),
            ),
            const SizedBox(width: MBSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Choisir un membre', style: MBText.title.copyWith(color: c.primary)),
                  if (place == 1) Text('Facultatif', style: MBText.bodySmall),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.primary),
          ],
        ),
      ),
    );
  }

  Widget _sectionType(MBThemeColors c) {
    return MBFormSection(
      icon: Icons.favorite_outline_rounded,
      title: 'Type d\'union',
      children: [
        Wrap(
          spacing: MBSpace.sm,
          runSpacing: MBSpace.sm,
          children: [
            for (final t in _types)
              ChoiceChip(
                avatar: Icon(
                  t.icone,
                  size: 18,
                  color: _type == t.valeur ? Colors.white : MBColors.textSecondary,
                ),
                label: Text(t.libelle),
                selected: _type == t.valeur,
                showCheckmark: false,
                onSelected: (_) => setState(() => _type = t.valeur),
              ),
          ],
        ),
      ],
    );
  }
}
