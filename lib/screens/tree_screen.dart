import 'dart:collection';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../database/personne_repository.dart';
import '../database/union_repository.dart';
import '../models/personne.dart';
import '../models/union.dart';
import '../services/api_service.dart';
import '../services/arbre_ancetres.dart';
import '../theme/mb_theme.dart';
import '../utils/personne_ui.dart';
import '../utils/photo.dart';
import '../widgets/arbre_ancetres_vue.dart';
import '../widgets/arbre_eventail_vue.dart';
import '../widgets/arbre_liste_vue.dart';
import '../widgets/mb/mb_components.dart';
import '../widgets/mb/choix_personne.dart';
import 'person_form_screen.dart';

// ── Constantes de mise en page (vue graphique) ──
const double _nodeW = 140.0;
const double _nodeH = 64.0;
const double _avatarR = 20.0; // rayon du cercle-photo
const double _coupleGap = 44.0;
const double _levelH = 160.0;
const double _hGap = 22.0;
const double _canvasPad = 80.0;

enum _Vue {
  generations('Générations', Icons.view_agenda_outlined),
  arbre('Arbre', Icons.account_tree_outlined),
  ancetres('Ancêtres', Icons.family_restroom_rounded),
  eventail('Éventail', Icons.donut_large_rounded),
  liste('Liste', Icons.table_rows_outlined);

  final String libelle;
  final IconData icone;
  const _Vue(this.libelle, this.icone);

  /// Vues qui remontent vers les ancêtres d'une personne.
  bool get ascendante => this == ancetres || this == eventail;
}

/// Arbre familial (maquette « Family Tree »).
///
/// « Générations » (cartes empilées, lisible d'une main) et les quatre modèles
/// du web : « Arbre » (zoomable), « Ancêtres », « Éventail » et « Liste ».
/// Dans « Générations », les personnes sans lien avec la racine choisie
/// restent visibles en fin de liste.
class TreeScreen extends StatefulWidget {
  /// Personne de départ ; si elle n'existe pas, l'aîné(e) de la famille.
  final String racineId;
  const TreeScreen({super.key, required this.racineId});

  @override
  State<TreeScreen> createState() => _TreeScreenState();
}

class _TreeScreenState extends State<TreeScreen> {
  final PersonneRepository _personneRepo = PersonneRepository();
  final UnionRepository _unionRepo = UnionRepository();

  Map<String, Personne> _personnes = {};
  List<Union> _unions = [];
  Map<String, List<Union>> _unionsByParent = {};
  Map<String, Union> _unionByChild = {};

  // Images préchargées pour la vue graphique : personId → dart:ui Image
  Map<String, ui.Image> _images = {};

  late String _racineId = widget.racineId;
  Map<String, int> _genMap = {};
  Map<String, Offset> _positions = {};
  double _canvasW = 2000;
  double _canvasH = 2000;
  bool _isLoading = true;
  bool _canEdit = false;
  _Vue _vue = _Vue.generations;

  // Vues Ancêtres et Éventail : personne de départ à part, car la racine par
  // défaut (l'aîné) n'a justement pas d'ancêtre connu.
  ArbreAncetres _ascendance = ArbreAncetres(personnes: const {}, unions: const []);
  String? _ancetresId;
  int _nbGenerations = 5;
  final Set<_Vue> _renversees = {};
  bool get _renverse => _renversees.contains(_vue);
  String get _departId => _vue.ascendante ? _ancetresId ?? _racineId : _racineId;

  final TransformationController _tc = TransformationController();

  @override
  void initState() {
    super.initState();
    ApiService.userCanEdit().then((v) {
      if (mounted) setState(() => _canEdit = v);
    });
    _charger();
  }

  @override
  void dispose() {
    _tc.dispose();
    for (final img in _images.values) {
      img.dispose();
    }
    super.dispose();
  }

  // ── Chargement ──────────────────────────────────

  Future<void> _charger() async {
    setState(() => _isLoading = true);
    try {
      final personnes = await _personneRepo.getAll();
      _personnes = {for (final p in personnes) p.id: p};
      _unions = await _unionRepo.getAll();

      _unionsByParent = {};
      _unionByChild = {};
      for (final u in _unions) {
        for (final pid in u.parentIds) {
          _unionsByParent.putIfAbsent(pid, () => []).add(u);
        }
        for (final eid in u.enfantIds) {
          _unionByChild[eid] = u;
        }
      }

      if (!_personnes.containsKey(_racineId)) _racineId = _racineParDefaut();
      _ascendance = ArbreAncetres(personnes: _personnes, unions: _unions);
      if (!_personnes.containsKey(_ancetresId)) _ancetresId = _ascendance.departParDefaut();
      _calculerPositions();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur chargement : $e')));
      }
    }
    if (mounted) setState(() => _isLoading = false);
    // Les photos ne servent qu'au graphe : chargées en arrière-plan.
    _chargerImages().then((_) {
      if (mounted) setState(() {});
    });
  }

  /// Racine par défaut : la personne née le plus tôt, sinon la première.
  String _racineParDefaut() {
    if (_personnes.isEmpty) return '';
    final dates = _personnes.values.where((p) => p.dateNaissance != null).toList()
      ..sort((a, b) => a.dateNaissance!.annee.compareTo(b.dateNaissance!.annee));
    return (dates.isNotEmpty ? dates.first : _personnes.values.first).id;
  }

  Future<void> _chargerImages() async {
    final newImages = <String, ui.Image>{};
    for (final p in _personnes.values) {
      final photo = PersonneUi.photo(p);
      if (photo == null) continue;
      final img = await _loadUiImage(photo);
      if (img != null) newImages[p.id] = img;
    }
    for (final old in _images.values) {
      old.dispose();
    }
    _images = newImages;
  }

  Future<ui.Image?> _loadUiImage(String path) async {
    try {
      final Uint8List bytes;
      if (estPhotoDistante(path)) {
        final res = await http.get(Uri.parse(path)).timeout(const Duration(seconds: 15));
        if (res.statusCode != 200) return null;
        bytes = res.bodyBytes;
      } else {
        final file = File(path);
        if (!await file.exists()) return null;
        bytes = await file.readAsBytes();
      }
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 80, targetHeight: 80);
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  // ── Générations (BFS bidirectionnel) + layout du graphe ──

  void _calculerPositions() {
    _genMap = {};
    _positions = {};
    if (_personnes.isEmpty) return;

    final genMap = <String, int>{};
    final queue = Queue<String>();
    genMap[_racineId] = 0;
    queue.add(_racineId);

    while (queue.isNotEmpty) {
      final pid = queue.removeFirst();
      final gen = genMap[pid]!;

      // Vers le bas : conjoint (même gen) + enfants (gen+1)
      for (final u in (_unionsByParent[pid] ?? [])) {
        for (final spouseId in u.parentIds) {
          if (!genMap.containsKey(spouseId) && _personnes.containsKey(spouseId)) {
            genMap[spouseId] = gen;
            queue.add(spouseId);
          }
        }
        for (final childId in u.enfantIds) {
          if (!genMap.containsKey(childId) && _personnes.containsKey(childId)) {
            genMap[childId] = gen + 1;
            queue.add(childId);
          }
        }
      }

      // Vers le haut : parents (gen-1) + frères/sœurs (même gen)
      final parentUnion = _unionByChild[pid];
      if (parentUnion != null) {
        for (final parentId in parentUnion.parentIds) {
          if (!genMap.containsKey(parentId) && _personnes.containsKey(parentId)) {
            genMap[parentId] = gen - 1;
            queue.add(parentId);
          }
        }
        for (final sibId in parentUnion.enfantIds) {
          if (!genMap.containsKey(sibId) && _personnes.containsKey(sibId)) {
            genMap[sibId] = gen;
            queue.add(sibId);
          }
        }
      }
    }
    _genMap = genMap;

    final byGen = <int, List<String>>{};
    for (final e in genMap.entries) {
      byGen.putIfAbsent(e.value, () => []).add(e.key);
    }
    if (byGen.isEmpty) return;

    final minGen = byGen.keys.reduce(min);
    final maxGen = byGen.keys.reduce(max);

    double maxRowW = 0;
    for (final people in byGen.values) {
      maxRowW = max(maxRowW, _calcRowWidth(people));
    }

    _canvasW = max(1200, maxRowW + _canvasPad * 2);
    _canvasH = max(800, (maxGen - minGen + 1) * _levelH + _canvasPad * 2);

    for (final entry in byGen.entries) {
      final y = _canvasPad + (entry.key - minGen) * _levelH + _nodeH / 2;
      _placeRow(entry.value, y);
    }
  }

  double _calcRowWidth(List<String> people) {
    final done = <String>{};
    double w = 0;
    int groups = 0;
    for (final pid in people) {
      if (done.contains(pid)) continue;
      done.add(pid);
      final spouse = _spouseIn(pid, people);
      if (spouse != null) {
        done.add(spouse);
        w += _nodeW * 2 + _coupleGap;
      } else {
        w += _nodeW;
      }
      groups++;
    }
    return w + max(0, groups - 1) * _hGap;
  }

  String? _spouseIn(String pid, List<String> people) {
    for (final u in (_unionsByParent[pid] ?? [])) {
      for (final sid in u.parentIds) {
        if (sid != pid && people.contains(sid)) return sid;
      }
    }
    return null;
  }

  void _placeRow(List<String> people, double y) {
    final rowW = _calcRowWidth(people);
    double x = _canvasW / 2 - rowW / 2;
    final done = <String>{};
    bool first = true;

    for (final pid in people) {
      if (done.contains(pid)) continue;
      done.add(pid);

      if (!first) x += _hGap;
      first = false;

      final spouse = _spouseIn(pid, people);
      if (spouse != null) {
        done.add(spouse);
        // Homme à gauche si possible
        final p = _personnes[pid];
        final s = _personnes[spouse];
        final leftId = (p?.sexe == 'M' || s?.sexe == 'F') ? pid : spouse;
        final rightId = leftId == pid ? spouse : pid;
        _positions[leftId] = Offset(x + _nodeW / 2, y);
        _positions[rightId] = Offset(x + _nodeW + _coupleGap + _nodeW / 2, y);
        x += _nodeW * 2 + _coupleGap;
      } else {
        _positions[pid] = Offset(x + _nodeW / 2, y);
        x += _nodeW;
      }
    }
  }

  // ── Actions ─────────────────────────────────────

  void _centrer() {
    if (!mounted) return;
    final brut = _positions[_racineId] ?? _positions.values.firstOrNull;
    if (brut == null) return;
    final pos = _affichee(brut);
    final s = MediaQuery.of(context).size;
    _tc.value = Matrix4.translationValues(s.width / 2 - pos.dx, s.height / 3 - pos.dy, 0);
  }

  /// Position à l'écran : en vue renversée, les ancêtres passent en bas.
  Offset _affichee(Offset o) =>
      _renversees.contains(_Vue.arbre) ? Offset(o.dx, _canvasH - o.dy) : o;

  void _changerVue(_Vue v) {
    setState(() => _vue = v);
    if (v == _Vue.arbre) WidgetsBinding.instance.addPostFrameCallback((_) => _centrer());
  }

  void _renverser() {
    setState(() => _renverse ? _renversees.remove(_vue) : _renversees.add(_vue));
    if (_vue == _Vue.arbre) WidgetsBinding.instance.addPostFrameCallback((_) => _centrer());
  }

  void _zoom(double facteur) {
    final s = MediaQuery.of(context).size;
    final centre = Offset(s.width / 2, s.height / 3);
    _tc.value = _tc.value.clone()
      ..translateByDouble(centre.dx, centre.dy, 0, 1)
      ..scaleByDouble(facteur, facteur, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
  }

  void _ouvrir(String id) =>
      Navigator.pushNamed(context, '/person/detail', arguments: id).then((_) => _charger());

  Future<void> _ajouter() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const PersonFormScreen()));
    _charger();
  }

  void _onTapDown(TapDownDetails d) {
    final tap = d.localPosition;
    String? best;
    double minDist = double.infinity;
    for (final e in _positions.entries) {
      final dist = (tap - _affichee(e.value)).distance;
      if (dist < 65 && dist < minDist) {
        minDist = dist;
        best = e.key;
      }
    }
    if (best != null) _ouvrir(best);
  }

  Future<void> _changerRacine() async {
    final choix = await choisirPersonne(
      context,
      personnes: _personnes.values.toList(),
      titre: 'Partir de…',
      sousTitre: _vue.ascendante
          ? 'Ses parents, grands-parents et ancêtres seront affichés.'
          : "L'arbre s'organise autour de la personne choisie.",
      selectionId: _departId,
    );
    if (choix == null || !mounted) return;
    final id = choix.id;
    if (_vue.ascendante) {
      setState(() => _ancetresId = id);
      return;
    }
    setState(() {
      _racineId = id;
      _calculerPositions();
    });
    if (_vue == _Vue.arbre) WidgetsBinding.instance.addPostFrameCallback((_) => _centrer());
  }

  // ── Build ────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final racine = _personnes[_departId];
    return Scaffold(
      appBar: MBTopBar(
        section: 'Arbre familial',
        actions: [
          IconButton(
            tooltip: 'Changer de personne de départ',
            onPressed: _personnes.isEmpty ? null : _changerRacine,
            icon: const Icon(Icons.person_search_rounded),
          ),
        ],
      ),
      floatingActionButton: _canEdit && !_isLoading
          ? FloatingActionButton.extended(
              onPressed: _ajouter,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Ajouter un membre'),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _personnes.isEmpty
          ? Center(
              child: MBEmptyState(
                icon: Icons.account_tree_rounded,
                title: 'Votre arbre est vide',
                message: 'Ajoutez les membres de la famille puis reliez-les par des unions.',
                actionLabel: _canEdit ? 'Ajouter un membre' : null,
                onAction: _ajouter,
              ),
            )
          : Column(
              children: [
                _SelecteurVue(vue: _vue, onChanged: _changerVue),
                if (racine != null && _vue != _Vue.liste)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(MBSpace.page, 0, MBSpace.page, 8),
                    child: Row(
                      children: [
                        Icon(Icons.my_location_rounded, size: 16, color: c.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(text: 'Départ : '),
                                TextSpan(
                                  text: racine.nomComplet,
                                  style: MBText.label.copyWith(color: c.primaryDark),
                                ),
                                if (!_vue.ascendante)
                                  TextSpan(text: ' · ${_personnes.length} membres'),
                              ],
                            ),
                            style: MBText.bodySmall,
                          ),
                        ),
                        GestureDetector(
                          onTap: _changerRacine,
                          child: Text('Changer', style: MBText.label.copyWith(color: c.primary)),
                        ),
                      ],
                    ),
                  ),
                if (_vue != _Vue.liste && _vue != _Vue.generations) _buildOptions(),
                Expanded(
                  child: switch (_vue) {
                    _Vue.generations => _buildGenerations(),
                    _Vue.arbre => _buildGraphe(),
                    _Vue.ancetres || _Vue.eventail => _buildAscendance(),
                    _Vue.liste => ArbreListeVue(
                      personnes: _personnes.values,
                      onTap: (p) => _ouvrir(p.id),
                      onRefresh: _charger,
                    ),
                  },
                ),
              ],
            ),
    );
  }

  // ── Vues « Ancêtres » et « Éventail » ───────────

  Widget _buildAscendance() {
    final noeud = _ascendance.construire(_departId, generations: _nbGenerations);
    if (noeud == null) return const SizedBox.shrink();
    void ouvrir(Personne p) => _ouvrir(p.id);
    return _vue == _Vue.ancetres
        ? ArbreAncetresVue(racine: noeud, renverse: _renverse, onTap: ouvrir)
        : ArbreEventailVue(racine: noeud, renverse: _renverse, onTap: ouvrir);
  }

  /// Vue renversée et, pour les ancêtres, nombre de générations.
  Widget _buildOptions() {
    final c = context.mb;
    return Padding(
      padding: const EdgeInsets.fromLTRB(MBSpace.page, 0, MBSpace.page, 8),
      child: Wrap(
        spacing: 8,
        children: [
          FilterChip(
            label: const Text('Vue renversée'),
            avatar: Icon(
              _vue == _Vue.arbre ? Icons.swap_vert_rounded : Icons.swap_horiz_rounded,
              size: 18,
              color: c.primaryDark,
            ),
            showCheckmark: false,
            selected: _renverse,
            backgroundColor: Colors.white,
            selectedColor: c.primaryBorder,
            onSelected: (_) => _renverser(),
          ),
          if (_vue.ascendante)
            PopupMenuButton<int>(
              tooltip: 'Nombre de générations',
              initialValue: _nbGenerations,
              onSelected: (n) => setState(() => _nbGenerations = n),
              itemBuilder: (_) => [
                for (final n in const [3, 4, 5, 6])
                  PopupMenuItem(value: n, child: Text('$n générations')),
              ],
              // Le menu gère l'appui : la puce ne sert que d'apparence.
              child: Chip(
                label: Text('$_nbGenerations générations'),
                avatar: Icon(Icons.expand_more_rounded, size: 18, color: c.primaryDark),
                backgroundColor: Colors.white,
              ),
            ),
        ],
      ),
    );
  }

  // ── Vue « Générations » ─────────────────────────

  Widget _buildGenerations() {
    final byGen = <int, List<Personne>>{};
    for (final e in _genMap.entries) {
      final p = _personnes[e.key];
      if (p != null) byGen.putIfAbsent(e.value, () => []).add(p);
    }
    final gens = byGen.keys.toList()..sort();
    final nonRelies = _personnes.values.where((p) => !_genMap.containsKey(p.id)).toList()
      ..sort((a, b) => a.nomComplet.compareTo(b.nomComplet));

    final children = <Widget>[];
    for (var i = 0; i < gens.length; i++) {
      final g = gens[i];
      final membres = _ordonner(byGen[g]!);
      final annees = membres.map((p) => p.dateNaissance?.annee).whereType<int>().toList()..sort();
      final periode = annees.isEmpty
          ? ''
          : annees.first == annees.last
          ? ' · ${annees.first}'
          : ' · ${annees.first}–${annees.last}';
      if (i > 0) children.add(_Connecteur(couple: false));
      children.add(
        _EnTeteGeneration(
          numero: i + 1,
          libelle: _libelleGeneration(g),
          periode: periode,
          terre: i == 0,
        ),
      );
      children.add(const SizedBox(height: 12));

      final racine = membres.where((p) => p.id == _racineId).toList();
      final autres = membres.where((p) => p.id != _racineId).toList();
      if (racine.isNotEmpty) {
        children.add(
          _CarteRacine(
            p: racine.first,
            enfants: _nbEnfants(racine.first.id),
            unions: (_unionsByParent[racine.first.id] ?? []).length,
            freres: (_unionByChild[racine.first.id]?.enfantIds.length ?? 1) - 1,
            onTap: () => _ouvrir(racine.first.id),
          ),
        );
        if (autres.isNotEmpty) children.add(const SizedBox(height: 12));
      }
      children.add(_grille(autres, g));
    }

    if (nonRelies.isNotEmpty) {
      children.add(const SizedBox(height: 28));
      children.add(
        _EnTeteGeneration(
          numero: null,
          libelle: 'Pas encore reliés à cette branche',
          periode: ' · ${nonRelies.length}',
          terre: false,
        ),
      );
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 12),
          child: Text(
            'Ajoutez une union (parents, conjoint) pour les placer dans l\'arbre.',
            textAlign: TextAlign.center,
            style: MBText.bodySmall,
          ),
        ),
      );
      children.add(_grille(nonRelies, null));
    }

    return RefreshIndicator(
      onRefresh: _charger,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(MBSpace.page, 4, MBSpace.page, 100),
        children: children,
      ),
    );
  }

  /// Grille à 2 colonnes : un couple occupe toujours une ligne entière
  /// (côte à côte), les personnes seules se rangent deux par deux.
  Widget _grille(List<Personne> membres, int? gen) {
    if (membres.isEmpty) return const SizedBox.shrink();
    final ids = membres.map((p) => p.id).toList();
    final lignes = <List<Personne>>[];
    final seuls = <Personne>[];
    final faits = <String>{};
    for (final p in membres) {
      if (faits.contains(p.id)) continue;
      faits.add(p.id);
      final sid = gen == null ? null : _spouseIn(p.id, ids);
      if (sid != null && !faits.contains(sid)) {
        faits.add(sid);
        lignes.add([p, _personnes[sid]!]);
      } else {
        seuls.add(p);
      }
    }
    for (var i = 0; i < seuls.length; i += 2) {
      lignes.add(seuls.sublist(i, min(i + 2, seuls.length)));
    }

    Widget carte(Personne p) => _CartePersonne(
      p: p,
      role: gen == null ? null : _role(p, gen),
      enfants: _nbEnfants(p.id),
      onTap: () => _ouvrir(p.id),
    );

    return Column(
      children: [
        for (var i = 0; i < lignes.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: carte(lignes[i][0])),
                const SizedBox(width: 12),
                Expanded(
                  child: lignes[i].length > 1 ? carte(lignes[i][1]) : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// Ordre d'affichage : couples côte à côte (homme à gauche), puis par âge.
  List<Personne> _ordonner(List<Personne> membres) {
    final tries = [...membres]
      ..sort((a, b) => (a.dateNaissance?.annee ?? 9999).compareTo(b.dateNaissance?.annee ?? 9999));
    final ids = tries.map((p) => p.id).toList();
    final out = <Personne>[];
    final faits = <String>{};
    for (final p in tries) {
      if (faits.contains(p.id)) continue;
      final sid = _spouseIn(p.id, ids);
      if (sid != null && !faits.contains(sid)) {
        final s = _personnes[sid]!;
        final homme = p.sexe == 'M' || s.sexe == 'F' ? p : s;
        out.addAll([homme, homme == p ? s : p]);
        faits.addAll([p.id, sid]);
      } else {
        out.add(p);
        faits.add(p.id);
      }
    }
    return out;
  }

  int _nbEnfants(String id) =>
      (_unionsByParent[id] ?? []).fold(0, (n, u) => n + u.enfantIds.length);

  String _libelleGeneration(int g) {
    final prenom = _personnes[_racineId] == null ? '' : PersonneUi.prenom(_personnes[_racineId]!);
    return switch (g) {
      <= -3 => 'Ancêtres',
      -2 => 'Grands-parents',
      -1 => 'Parents',
      0 => 'Branche de $prenom',
      1 => 'Enfants',
      2 => 'Petits-enfants',
      3 => 'Arrière-petits-enfants',
      _ => 'Descendants',
    };
  }

  /// Lien avec la personne de départ, affiché au-dessus du nom.
  String? _role(Personne p, int gen) {
    final f = p.sexe == 'F';
    final unionRacine = _unionByChild[_racineId];
    final conjoint = (_unionsByParent[_racineId] ?? []).any((u) => u.parentIds.contains(p.id));
    if (conjoint) return f ? 'Épouse' : 'Époux';
    // Conjoint(e) entré(e) dans la famille par alliance : pas de parents dans
    // l'arbre, mais en union avec quelqu'un de la même génération.
    if (_unionByChild[p.id] == null) {
      for (final u in (_unionsByParent[p.id] ?? [])) {
        for (final sid in u.parentIds) {
          final s = _personnes[sid];
          if (sid != p.id && s != null && _genMap[sid] == gen) {
            return '${f ? 'Épouse' : 'Époux'} de ${PersonneUi.prenom(s)}';
          }
        }
      }
    }
    switch (gen) {
      case -1:
        if (unionRacine?.parentIds.contains(p.id) == true) return f ? 'Mère' : 'Père';
        return f ? 'Tante' : 'Oncle';
      case -2:
        return f ? 'Grand-mère' : 'Grand-père';
      case 0:
        if (unionRacine?.enfantIds.contains(p.id) == true) return f ? 'Sœur' : 'Frère';
        return f ? 'Cousine' : 'Cousin';
      case 1:
        final enfant = (_unionsByParent[_racineId] ?? []).any((u) => u.enfantIds.contains(p.id));
        if (enfant) return f ? 'Fille' : 'Fils';
        return f ? 'Nièce' : 'Neveu';
      case 2:
        return f ? 'Petite-fille' : 'Petit-fils';
    }
    return null;
  }

  // ── Vue « Arbre » ──────────────────────────────

  Widget _buildGraphe() {
    final c = context.mb;
    return Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            transformationController: _tc,
            minScale: 0.05,
            maxScale: 5.0,
            constrained: false,
            boundaryMargin: const EdgeInsets.all(400),
            child: GestureDetector(
              onTapDown: _onTapDown,
              child: SizedBox(
                width: _canvasW,
                height: _canvasH,
                child: CustomPaint(
                  painter: _ArbrePainter(
                    primary: c.primary,
                    primaryDark: c.primaryDark,
                    positions: _positions,
                    renverse: _renversees.contains(_Vue.arbre),
                    personnes: _personnes,
                    unions: _unions,
                    images: _images,
                    racineId: _racineId,
                  ),
                  size: Size(_canvasW, _canvasH),
                ),
              ),
            ),
          ),
        ),
        // Commandes de zoom (maquette : colonne blanche à droite)
        Positioned(
          right: MBSpace.page,
          top: 8,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(MBRadius.xl),
              boxShadow: MBShadow.md,
            ),
            child: Column(
              children: [
                IconButton(
                  tooltip: 'Zoomer',
                  onPressed: () => _zoom(1.25),
                  icon: const Icon(Icons.add),
                ),
                IconButton(
                  tooltip: 'Dézoomer',
                  onPressed: () => _zoom(0.8),
                  icon: const Icon(Icons.remove),
                ),
                IconButton(
                  tooltip: 'Recentrer',
                  onPressed: () {
                    _tc.value = Matrix4.identity();
                    WidgetsBinding.instance.addPostFrameCallback((_) => _centrer());
                  },
                  icon: Icon(Icons.my_location_rounded, color: c.primary),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: MBSpace.page,
          bottom: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(MBRadius.full),
              boxShadow: MBShadow.xs,
            ),
            child: Row(
              children: [
                _legende(const Color(0xFF3B82F6), 'Homme'),
                const SizedBox(width: 12),
                _legende(const Color(0xFFEC4899), 'Femme'),
                const SizedBox(width: 12),
                _legende(c.primary, 'Départ'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _legende(Color color, String label) => Row(
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(label, style: MBText.bodySmall.copyWith(fontSize: 11)),
    ],
  );
}

/// Choix du modèle d'arbre, sur une ligne qui défile.
class _SelecteurVue extends StatelessWidget {
  final _Vue vue;
  final ValueChanged<_Vue> onChanged;
  const _SelecteurVue({required this.vue, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: MBSpace.page),
        children: [
          for (final v in _Vue.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(v.libelle),
                avatar: Icon(v.icone, size: 18, color: v == vue ? Colors.white : c.primaryDark),
                showCheckmark: false,
                selected: v == vue,
                backgroundColor: Colors.white,
                selectedColor: c.primary,
                labelStyle: MBText.label.copyWith(
                  color: v == vue ? Colors.white : MBColors.textPrimary,
                ),
                onSelected: (_) => onChanged(v),
              ),
            ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────
// Éléments de la vue « Générations »
// ──────────────────────────────────────────────

class _EnTeteGeneration extends StatelessWidget {
  final int? numero;
  final String libelle;
  final String periode;
  final bool terre;
  const _EnTeteGeneration({
    required this.numero,
    required this.libelle,
    required this.periode,
    required this.terre,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final fg = terre ? MBColors.terre : c.primaryDark;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: terre ? MBColors.terreBg : c.bgMuted,
          borderRadius: BorderRadius.circular(MBRadius.full),
        ),
        child: Text(
          '${numero != null ? 'GÉNÉRATION $numero · ' : ''}${libelle.toUpperCase()}$periode',
          textAlign: TextAlign.center,
          style: MBText.overline.copyWith(color: fg, fontSize: 10.5),
        ),
      ),
    );
  }
}

class _Connecteur extends StatelessWidget {
  final bool couple;
  const _Connecteur({required this.couple});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return SizedBox(
      height: 36,
      child: Center(
        child: Column(
          children: [
            Container(width: 2, height: 26, color: c.primaryLight),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: c.primaryLight, shape: BoxShape.circle),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartePersonne extends StatelessWidget {
  final Personne p;
  final String? role;
  final int enfants;
  final VoidCallback onTap;
  const _CartePersonne({
    required this.p,
    required this.role,
    required this.enfants,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final vivant = PersonneUi.estVivant(p);
    final f = p.sexe == 'F';
    return MBCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MBAvatar(
                initials: PersonneUi.initiales(p),
                photo: PersonneUi.photo(p),
                size: 44,
                ring: true,
                ringColor: vivant ? c.primaryLight : MBColors.border,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (role != null)
                      Text(
                        role!.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MBText.overline.copyWith(
                          fontSize: 9.5,
                          color: f ? MBColors.terre : c.primary,
                        ),
                      ),
                    Text(
                      PersonneUi.prenom(p),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MBText.h3,
                    ),
                    Text(
                      PersonneUi.nom(p),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MBText.bodySmall.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  PersonneUi.dates(p) ?? 'Date inconnue',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MBText.bodySmall.copyWith(fontSize: 11),
                ),
              ),
              if (enfants > 0)
                MBPill(label: '$enfants', icon: Icons.escalator_warning_rounded, dense: true),
            ],
          ),
          if ((p.lieuNaissance ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.place_outlined, size: 14, color: MBColors.terre),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    p.lieuNaissance!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MBText.label.copyWith(fontSize: 11),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 18, color: MBColors.textMuted),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Carte mise en avant de la personne de départ (maquette « Lineage Keeper »).
class _CarteRacine extends StatelessWidget {
  final Personne p;
  final int enfants;
  final int unions;
  final int freres;
  final VoidCallback onTap;
  const _CarteRacine({
    required this.p,
    required this.enfants,
    required this.unions,
    required this.freres,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        MBCard(
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
          border: Border.all(color: c.primary, width: 1.5),
          radius: BorderRadius.circular(MBRadius.hero),
          child: Column(
            children: [
              Row(
                children: [
                  MBAvatar(
                    initials: PersonneUi.initiales(p),
                    photo: PersonneUi.photo(p),
                    size: 64,
                    ring: true,
                    ringColor: c.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.nomComplet, style: MBText.h1.copyWith(fontSize: 20)),
                        if ((p.lieuNaissance ?? '').isNotEmpty)
                          Row(
                            children: [
                              Icon(Icons.place_outlined, size: 14, color: MBColors.terre),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  p.lieuNaissance!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: MBText.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        Text(PersonneUi.dates(p) ?? 'Date inconnue', style: MBText.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: c.primaryBg,
                  borderRadius: BorderRadius.circular(MBRadius.xl),
                ),
                child: Row(
                  children: [
                    _chiffre(
                      context,
                      '$enfants',
                      enfants > 1 ? 'Enfants' : 'Enfant',
                      c.primaryDark,
                    ),
                    _chiffre(context, '$unions', unions > 1 ? 'Unions' : 'Union', MBColors.terre),
                    _chiffre(context, '${freres < 0 ? 0 : freres}', 'Frères/sœurs', c.primaryDark),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: -11,
          right: 18,
          child: MBPill(
            label: 'Personne de départ',
            icon: Icons.my_location_rounded,
            color: Colors.white,
            background: c.primaryDark,
            dense: true,
          ),
        ),
      ],
    );
  }

  Widget _chiffre(BuildContext context, String v, String l, Color col) => Expanded(
    child: Column(
      children: [
        Text(v, style: MBText.h1.copyWith(color: col, height: 1.1)),
        Text(l, style: MBText.bodySmall.copyWith(fontSize: 11)),
      ],
    ),
  );
}

// ──────────────────────────────────────────────
// PAINTER
// ──────────────────────────────────────────────

class _ArbrePainter extends CustomPainter {
  final Map<String, Offset> positions;
  final Map<String, Personne> personnes;
  final List<Union> unions;
  final Map<String, ui.Image> images;
  final String racineId;
  final Color primary;
  final Color primaryDark;
  final bool renverse;

  _ArbrePainter({
    required this.renverse,
    required this.primary,
    required this.primaryDark,
    required this.positions,
    required this.personnes,
    required this.unions,
    required this.images,
    required this.racineId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _drawBackground(canvas, size);
    // Vue renversée : les traits sont retournés, les cartes seulement
    // déplacées pour que leur texte reste lisible.
    canvas.save();
    if (renverse) {
      canvas.translate(0, size.height);
      canvas.scale(1, -1);
    }
    _drawConnections(canvas);
    canvas.restore();
    _drawNodes(canvas, size);
  }

  // ── Fond à points ────────────────────────────

  void _drawBackground(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = primary.withValues(alpha: 0.04)
      ..style = PaintingStyle.fill;
    const step = 40.0;
    for (double x = 0; x < size.width; x += step) {
      for (double y = 0; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.5, paint);
      }
    }
  }

  Paint get _linePaint => Paint()
    ..color = primary.withValues(alpha: 0.5)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  // ── Connexions ────────────────────────────────

  void _drawConnections(Canvas canvas) {
    for (final u in unions) {
      final parentPositions = u.parentIds.map((id) => positions[id]).whereType<Offset>().toList();

      Offset anchor;

      if (parentPositions.length >= 2) {
        final sorted = [...parentPositions]..sort((a, b) => a.dx.compareTo(b.dx));
        final left = sorted.first;
        final right = sorted.last;

        canvas.drawLine(
          Offset(left.dx + _nodeW / 2, left.dy),
          Offset(right.dx - _nodeW / 2, right.dy),
          _linePaint,
        );

        final mid = Offset((left.dx + right.dx) / 2, left.dy);
        canvas.drawCircle(
          mid,
          6,
          Paint()
            ..color = primary
            ..style = PaintingStyle.fill,
        );
        canvas.drawCircle(
          mid,
          6,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        anchor = mid;
      } else if (parentPositions.length == 1) {
        anchor = parentPositions.first;
      } else {
        continue;
      }

      final childPositions = u.enfantIds.map((eid) => positions[eid]).whereType<Offset>().toList();
      if (childPositions.isEmpty) continue;

      final fromY = anchor.dy + _nodeH / 2;
      final barY = childPositions.map((p) => p.dy).reduce(min) - _nodeH / 2 - 16;

      canvas.drawLine(Offset(anchor.dx, fromY), Offset(anchor.dx, barY), _linePaint);

      if (childPositions.length > 1) {
        final minX = childPositions.map((p) => p.dx).reduce(min);
        final maxX = childPositions.map((p) => p.dx).reduce(max);
        canvas.drawLine(Offset(minX, barY), Offset(maxX, barY), _linePaint);
      }

      for (final cp in childPositions) {
        canvas.drawLine(Offset(cp.dx, barY), Offset(cp.dx, cp.dy - _nodeH / 2), _linePaint);
      }
    }
  }

  // ── Nœuds ─────────────────────────────────────

  void _drawNodes(Canvas canvas, Size size) {
    // Racine dessinée en dernier (au premier plan)
    final entries = positions.entries.toList()
      ..sort(
        (a, b) => a.key == racineId
            ? 1
            : b.key == racineId
            ? -1
            : 0,
      );
    for (final e in entries) {
      final p = personnes[e.key];
      if (p != null) {
        final pos = renverse ? Offset(e.value.dx, size.height - e.value.dy) : e.value;
        _drawPersonne(canvas, p, pos, isRacine: e.key == racineId);
      }
    }
  }

  void _drawPersonne(Canvas canvas, Personne p, Offset pos, {required bool isRacine}) {
    final l = pos.dx - _nodeW / 2;
    final t = pos.dy - _nodeH / 2;
    final r = pos.dx + _nodeW / 2;
    final b = pos.dy + _nodeH / 2;
    final rr = RRect.fromLTRBR(l, t, r, b, const Radius.circular(12));

    // Ombre portée
    canvas.drawRRect(
      rr.shift(const Offset(0, 3)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.15)
        ..style = PaintingStyle.fill,
    );

    // Couleur de fond selon sexe/statut
    final Color fill;
    final Color border;
    if (isRacine) {
      fill = primary;
      border = primaryDark;
    } else if (p.sexe == 'M') {
      fill = const Color(0xFF3B82F6);
      border = const Color(0xFF2563EB);
    } else if (p.sexe == 'F') {
      fill = const Color(0xFFEC4899);
      border = const Color(0xFFDB2777);
    } else {
      fill = const Color(0xFF6B7280);
      border = const Color(0xFF4B5563);
    }

    canvas.drawRRect(
      rr,
      Paint()
        ..color = fill
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = isRacine ? 3 : 2,
    );

    // Halo lumineux pour la racine
    if (isRacine) {
      canvas.drawRRect(
        rr.inflate(4),
        Paint()
          ..color = primary.withValues(alpha: 0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    // ── Avatar (cercle photo, côté gauche) ──────
    final avatarCenter = Offset(l + 8 + _avatarR, pos.dy);
    final avatarRect = Rect.fromCenter(
      center: avatarCenter,
      width: _avatarR * 2,
      height: _avatarR * 2,
    );

    final img = images[p.id];
    if (img != null) {
      // Photo clippée en cercle
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(avatarRect, const Radius.circular(_avatarR)));
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        avatarRect,
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
    } else {
      // Fallback : cercle semi-transparent + initiale
      canvas.drawCircle(
        avatarCenter,
        _avatarR,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.25)
          ..style = PaintingStyle.fill,
      );
      final initial = (p.prenoms?.isNotEmpty == true ? p.prenoms![0] : '?').toUpperCase();
      _text(
        canvas,
        initial,
        avatarCenter,
        const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800),
      );
    }

    // Bordure de l'avatar
    canvas.drawCircle(
      avatarCenter,
      _avatarR,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // ── Texte (à droite de l'avatar) ────────────
    final textLeft = avatarCenter.dx + _avatarR + 6;
    final textMaxW = r - textLeft - 4;
    final textCx = textLeft + textMaxW / 2;

    final prenom = (p.prenoms?.split(' ').first ?? '').trim();
    final nom = (p.nomUsage?.isNotEmpty == true ? p.nomUsage! : p.nomNaissance ?? '').trim();

    _text(
      canvas,
      prenom,
      Offset(textCx, pos.dy - (nom.isNotEmpty ? 9 : 0)),
      const TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        shadows: [Shadow(color: Colors.black26, offset: Offset(0, 1))],
      ),
      maxW: textMaxW,
    );

    if (nom.isNotEmpty) {
      _text(
        canvas,
        nom,
        Offset(textCx, pos.dy + 9),
        const TextStyle(
          color: Colors.white70,
          fontSize: 9.5,
          shadows: [Shadow(color: Colors.black26, offset: Offset(0, 1))],
        ),
        maxW: textMaxW,
      );
    }

    // Année de naissance (coin bas-droit)
    if (p.dateNaissance != null) {
      _text(
        canvas,
        '${p.dateNaissance!.annee}',
        Offset(r - 6, b - 8),
        const TextStyle(color: Colors.white54, fontSize: 8),
        align: TextAlign.right,
        maxW: 40,
      );
    }
  }

  void _text(
    Canvas canvas,
    String text,
    Offset center,
    TextStyle style, {
    TextAlign align = TextAlign.center,
    double maxW = _nodeW - 8,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxW);
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(_ArbrePainter old) =>
      old.positions != positions ||
      old.unions != unions ||
      old.images != images ||
      old.renverse != renverse ||
      old.racineId != racineId;
}
