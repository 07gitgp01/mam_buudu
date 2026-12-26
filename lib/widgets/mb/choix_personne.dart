import 'package:flutter/material.dart';
import '../../models/personne.dart';
import '../../theme/mb_theme.dart';
import '../../utils/personne_ui.dart';
import 'mb_components.dart';

/// Ouvre une feuille avec recherche pour choisir un membre de la famille.
///
/// [exclure] retire des personnes de la liste (déjà choisies, par ex.) ;
/// [selectionId] marque la personne actuelle d'une coche.
Future<Personne?> choisirPersonne(
  BuildContext context, {
  required List<Personne> personnes,
  required String titre,
  String? sousTitre,
  Set<String> exclure = const {},
  String? selectionId,
}) {
  return showModalBottomSheet<Personne>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ChoixPersonne(
      personnes: personnes.where((p) => !exclure.contains(p.id)).toList(),
      titre: titre,
      sousTitre: sousTitre,
      selectionId: selectionId,
    ),
  );
}

class _ChoixPersonne extends StatefulWidget {
  final List<Personne> personnes;
  final String titre;
  final String? sousTitre;
  final String? selectionId;

  const _ChoixPersonne({
    required this.personnes,
    required this.titre,
    this.sousTitre,
    this.selectionId,
  });

  @override
  State<_ChoixPersonne> createState() => _ChoixPersonneState();
}

class _ChoixPersonneState extends State<_ChoixPersonne> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final q = _q.trim().toLowerCase();
    final liste = widget.personnes.where((p) => p.nomComplet.toLowerCase().contains(q)).toList()
      ..sort((a, b) => a.nomComplet.compareTo(b.nomComplet));
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.75,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(MBSpace.page, 0, MBSpace.page, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.titre, style: MBText.h2),
                if (widget.sousTitre != null) Text(widget.sousTitre!, style: MBText.bodySmall),
                const SizedBox(height: 12),
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Rechercher un membre',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (v) => setState(() => _q = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: liste.isEmpty
                ? const MBEmptyState(
                    icon: Icons.person_search_outlined,
                    title: 'Aucun membre trouvé',
                    message: 'Essayez un autre nom.',
                  )
                : ListView.builder(
                    itemCount: liste.length,
                    itemBuilder: (ctx, i) {
                      final p = liste[i];
                      return ListTile(
                        leading: MBAvatar(
                          initials: PersonneUi.initiales(p),
                          photo: PersonneUi.photo(p),
                          size: 40,
                        ),
                        title: Text(p.nomComplet),
                        subtitle: Text(PersonneUi.dates(p) ?? 'Date inconnue'),
                        trailing: p.id == widget.selectionId
                            ? Icon(Icons.check_circle_rounded, color: c.primary)
                            : null,
                        onTap: () => Navigator.pop(ctx, p),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
