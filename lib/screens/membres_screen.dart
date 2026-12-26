import 'package:flutter/material.dart';
import '../database/personne_repository.dart';
import '../models/personne.dart';
import '../services/api_service.dart';
import '../theme/mb_theme.dart';
import '../utils/personne_ui.dart';
import '../widgets/mb/mb_components.dart';
import 'person_detail_screen.dart';
import 'person_form_screen.dart';

enum _Filtre { tous, vivants, disparus, hommes, femmes }

enum _Tri { nom, aine, jeune }

/// Liste des membres : recherche (nom, lieu, année), filtres, tri,
/// regroupement alphabétique. Remplace l'ancienne liste et la recherche.
class MembresScreen extends StatefulWidget {
  const MembresScreen({super.key});

  @override
  State<MembresScreen> createState() => _MembresScreenState();
}

class _MembresScreenState extends State<MembresScreen> {
  List<Personne> _toutes = [];
  bool _chargement = true;
  bool _peutModifier = false;
  String _q = '';
  final _rechercheCtrl = TextEditingController();
  _Filtre _filtre = _Filtre.tous;
  _Tri _tri = _Tri.nom;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _rechercheCtrl.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    final toutes = await PersonneRepository().getAll();
    final edit = await ApiService.userCanEdit();
    if (!mounted) return;
    setState(() {
      _toutes = toutes;
      _peutModifier = edit;
      _chargement = false;
    });
  }

  bool _correspond(Personne p) {
    final q = _q.trim().toLowerCase();
    if (q.isNotEmpty) {
      final texte = [
        p.nomComplet,
        p.lieuNaissance ?? '',
        p.dateNaissance?.annee.toString() ?? '',
      ].join(' ').toLowerCase();
      if (!texte.contains(q)) return false;
    }
    return switch (_filtre) {
      _Filtre.tous => true,
      _Filtre.vivants => PersonneUi.estVivant(p),
      _Filtre.disparus => !PersonneUi.estVivant(p),
      _Filtre.hommes => p.sexe == 'M',
      _Filtre.femmes => p.sexe == 'F',
    };
  }

  List<Personne> get _liste {
    final l = _toutes.where(_correspond).toList();
    int annee(Personne p, int defaut) => p.dateNaissance?.annee ?? defaut;
    switch (_tri) {
      case _Tri.nom:
        l.sort((a, b) => _cle(a).compareTo(_cle(b)));
      case _Tri.aine:
        l.sort((a, b) => annee(a, 9999).compareTo(annee(b, 9999)));
      case _Tri.jeune:
        l.sort((a, b) => annee(b, -1).compareTo(annee(a, -1)));
    }
    return l;
  }

  String _cle(Personne p) => '${PersonneUi.nom(p)} ${PersonneUi.prenom(p)}'.trim().toLowerCase();

  String _lettre(Personne p) {
    final n = PersonneUi.nom(p).trim();
    final base = n.isNotEmpty ? n : PersonneUi.prenom(p).trim();
    if (base.isEmpty) return '#';
    const accents = {
      'É': 'E',
      'È': 'E',
      'Ê': 'E',
      'À': 'A',
      'Â': 'A',
      'Î': 'I',
      'Ô': 'O',
      'Ç': 'C',
    };
    final l = base[0].toUpperCase();
    return accents[l] ?? l;
  }

  Future<void> _ouvrir(Personne p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PersonDetailScreen(personneId: p.id)),
    );
    _charger();
  }

  Future<void> _ajouter() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const PersonFormScreen()));
    _charger();
  }

  int _compte(_Filtre f) {
    final avant = _filtre;
    _filtre = f;
    final n = _toutes.where(_correspond).length;
    _filtre = avant;
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final liste = _liste;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(
        title: Text('Membres${_chargement ? '' : ' (${_toutes.length})'}'),
        actions: [
          PopupMenuButton<_Tri>(
            tooltip: 'Trier',
            icon: const Icon(Icons.sort_rounded),
            initialValue: _tri,
            onSelected: (t) => setState(() => _tri = t),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _Tri.nom, child: Text('Par nom')),
              PopupMenuItem(value: _Tri.aine, child: Text('Du plus âgé au plus jeune')),
              PopupMenuItem(value: _Tri.jeune, child: Text('Du plus jeune au plus âgé')),
            ],
          ),
        ],
      ),
      floatingActionButton: _peutModifier
          ? FloatingActionButton.extended(
              onPressed: _ajouter,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Ajouter'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(MBSpace.page, 0, MBSpace.page, MBSpace.sm),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Nom, lieu ou année de naissance',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _rechercheCtrl.clear();
                          setState(() => _q = '');
                        },
                      ),
              ),
              controller: _rechercheCtrl,
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: MBSpace.page),
              children: [
                for (final (f, libelle) in [
                  (_Filtre.tous, 'Tous'),
                  (_Filtre.vivants, 'Vivants'),
                  (_Filtre.disparus, 'Disparus'),
                  (_Filtre.hommes, 'Hommes'),
                  (_Filtre.femmes, 'Femmes'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: MBSpace.sm),
                    child: ChoiceChip(
                      label: Text('$libelle (${_compte(f)})'),
                      selected: _filtre == f,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _filtre = f),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _chargement
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _charger,
                    child: liste.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 60),
                              MBEmptyState(
                                icon: Icons.person_search_outlined,
                                title: _toutes.isEmpty ? 'Aucun membre' : 'Aucun résultat',
                                message: _toutes.isEmpty
                                    ? 'Ajoutez la première personne de votre arbre.'
                                    : 'Essayez un autre nom ou un autre filtre.',
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(
                              MBSpace.page,
                              MBSpace.sm,
                              MBSpace.page,
                              96,
                            ),
                            itemCount: liste.length,
                            itemBuilder: (_, i) {
                              final p = liste[i];
                              final entete =
                                  _tri == _Tri.nom &&
                                  (i == 0 || _lettre(liste[i - 1]) != _lettre(p));
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (entete)
                                    Padding(
                                      padding: EdgeInsets.only(
                                        top: i == 0 ? 0 : MBSpace.md,
                                        bottom: MBSpace.sm,
                                        left: 4,
                                      ),
                                      child: Text(
                                        _lettre(p),
                                        style: MBText.overline.copyWith(color: c.primary),
                                      ),
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: MBSpace.sm),
                                    child: _Ligne(personne: p, onTap: () => _ouvrir(p)),
                                  ),
                                ],
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Ligne extends StatelessWidget {
  final Personne personne;
  final VoidCallback onTap;
  const _Ligne({required this.personne, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = personne;
    final vivant = PersonneUi.estVivant(p);
    final lieu = p.lieuNaissance;
    return MBCard(
      onTap: onTap,
      padding: const EdgeInsets.all(MBSpace.md),
      child: Row(
        children: [
          MBAvatar(
            initials: PersonneUi.initiales(p),
            photo: PersonneUi.photo(p),
            size: 48,
            ring: !vivant,
            ringColor: MBColors.textMuted,
          ),
          const SizedBox(width: MBSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.nomComplet,
                  style: MBText.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  [
                    PersonneUi.dates(p) ?? 'Date inconnue',
                    if (lieu != null && lieu.isNotEmpty) lieu,
                  ].join(' · '),
                  style: MBText.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (!vivant)
            const Padding(
              padding: EdgeInsets.only(left: MBSpace.sm),
              child: Icon(Icons.local_florist_outlined, size: 18, color: MBColors.textMuted),
            ),
          const Icon(Icons.chevron_right_rounded, color: MBColors.textMuted),
        ],
      ),
    );
  }
}
