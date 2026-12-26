import 'package:flutter/material.dart';

import '../models/date_partielle.dart';
import '../models/personne.dart';
import '../theme/mb_theme.dart';
import '../utils/personne_ui.dart';
import 'mb/mb_components.dart';

enum TriListe { nom, naissance, deces }

/// Recherche et tri de la vue « Liste » ; les dates inconnues restent à la fin.
List<Personne> trierListe(
  Iterable<Personne> personnes, {
  String recherche = '',
  TriListe tri = TriListe.nom,
  bool croissant = true,
}) {
  final q = recherche.trim().toLowerCase();
  final sens = croissant ? 1 : -1;
  int parNom(Personne a, Personne b) =>
      a.nomComplet.toLowerCase().compareTo(b.nomComplet.toLowerCase());
  int cle(DatePartielle d) => d.annee * 10000 + (d.mois ?? 0) * 100 + (d.jour ?? 0);

  return personnes.where((p) => p.nomComplet.toLowerCase().contains(q)).toList()..sort((a, b) {
    if (tri == TriListe.nom) return parNom(a, b) * sens;
    final da = tri == TriListe.naissance ? a.dateNaissance : a.dateDeces;
    final db = tri == TriListe.naissance ? b.dateNaissance : b.dateDeces;
    if (da == null || db == null) {
      if (da == null && db == null) return parNom(a, b);
      return da == null ? 1 : -1;
    }
    final d = cle(da).compareTo(cle(db));
    return d == 0 ? parNom(a, b) : d * sens;
  });
}

/// Vue « Liste » de l'arbre : tous les membres, avec recherche et tri.
class ArbreListeVue extends StatefulWidget {
  final Iterable<Personne> personnes;
  final ValueChanged<Personne> onTap;
  final RefreshCallback onRefresh;

  const ArbreListeVue({
    super.key,
    required this.personnes,
    required this.onTap,
    required this.onRefresh,
  });

  @override
  State<ArbreListeVue> createState() => _ArbreListeVueState();
}

class _ArbreListeVueState extends State<ArbreListeVue> {
  String _recherche = '';
  TriListe _tri = TriListe.nom;
  bool _croissant = true;

  void _trier(TriListe t) => setState(() {
    _croissant = t == _tri ? !_croissant : true;
    _tri = t;
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final liste = trierListe(
      widget.personnes,
      recherche: _recherche,
      tri: _tri,
      croissant: _croissant,
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, 0, MBSpace.page, 8),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Rechercher une personne',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (v) => setState(() => _recherche = v),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: MBSpace.page),
            children: [
              for (final (t, libelle) in const [
                (TriListe.nom, 'Nom'),
                (TriListe.naissance, 'Naissance'),
                (TriListe.deces, 'Décès'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(libelle),
                    avatar: t == _tri
                        ? Icon(
                            _croissant ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                            size: 16,
                            color: c.primaryDark,
                            semanticLabel: _croissant ? 'Croissant' : 'Décroissant',
                          )
                        : null,
                    backgroundColor: t == _tri ? c.bgMuted : Colors.white,
                    onPressed: () => _trier(t),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(MBSpace.page, 4, MBSpace.page, 100),
              itemCount: liste.isEmpty ? 1 : liste.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                if (liste.isEmpty) {
                  return const MBEmptyState(
                    icon: Icons.person_search_outlined,
                    title: 'Aucun résultat',
                    message: 'Aucune personne ne correspond à cette recherche.',
                  );
                }
                final p = liste[i];
                return MBCard(
                  onTap: () => widget.onTap(p),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      MBAvatar(
                        initials: PersonneUi.initiales(p),
                        photo: PersonneUi.photo(p),
                        size: 40,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.nomComplet, style: MBText.title),
                            Text(
                              [
                                PersonneUi.dates(p) ?? 'Date inconnue',
                                if ((p.lieuNaissance ?? '').isNotEmpty) p.lieuNaissance!,
                              ].join(' · '),
                              style: MBText.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: MBColors.textMuted),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
