import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../models/personne.dart';
import '../models/union.dart';
import '../database/personne_repository.dart';
import '../database/union_repository.dart';
import '../theme/mb_theme.dart';
import '../utils/personne_ui.dart';
import '../widgets/mb/choix_personne.dart';
import '../widgets/mb/mb_components.dart';
import '../services/html_generator.dart';
import '../services/livret_export_service.dart';

class LivretScreen extends StatefulWidget {
  const LivretScreen({super.key});

  @override
  State<LivretScreen> createState() => _LivretScreenState();
}

class _LivretScreenState extends State<LivretScreen> {
  List<Personne> _toutesPersonnes = [];
  Map<String, List<Union>> _unionsParPersonne = {};
  Map<String, List<Personne>> _enfantsParPersonne = {};
  Personne? _racineSelectionnee;
  bool _chargement = true;
  bool _occupe = false;

  @override
  void initState() {
    super.initState();
    _chargerPersonnes();
  }

  /// Charge l'arbre réel depuis le cache local (rempli par l'API).
  Future<void> _chargerPersonnes() async {
    final personnes = await PersonneRepository().getAll();
    final unions = await UnionRepository().getAll();
    final parId = {for (final p in personnes) p.id: p};
    final unionsPar = <String, List<Union>>{};
    final enfantsPar = <String, List<Personne>>{};
    for (final u in unions) {
      for (final pid in u.parentIds) {
        unionsPar.putIfAbsent(pid, () => []).add(u);
        enfantsPar
            .putIfAbsent(pid, () => [])
            .addAll(u.enfantIds.map((e) => parId[e]).whereType<Personne>());
      }
    }
    // Racine par défaut : la personne la plus ancienne, comme l'arbre.
    final tries = personnes.toList()
      ..sort((a, b) => (a.dateNaissance?.annee ?? 9999).compareTo(b.dateNaissance?.annee ?? 9999));
    if (!mounted) return;
    setState(() {
      _toutesPersonnes = personnes;
      _unionsParPersonne = unionsPar;
      _enfantsParPersonne = enfantsPar;
      _racineSelectionnee = tries.isEmpty ? null : tries.first;
      _chargement = false;
    });
  }

  String? _genererLivret() {
    final racine = _racineSelectionnee;
    if (racine == null) return null;
    return HtmlGenerator.genererLivret(
      racine: racine,
      toutesPersonnes: _toutesPersonnes,
      unionsParPersonne: _unionsParPersonne,
      enfantsParPersonne: _enfantsParPersonne,
    );
  }

  Future<void> _action(Future<void> Function(String html) f) async {
    final html = _genererLivret();
    if (html == null) return;
    setState(() => _occupe = true);
    try {
      await f(html);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Échec : $e'), backgroundColor: MBColors.error));
      }
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  Future<void> _choisirRacine() async {
    final p = await choisirPersonne(
      context,
      personnes: _toutesPersonnes,
      titre: 'Partir de…',
      sousTitre: 'Le livret commence par cette personne.',
      selectionId: _racineSelectionnee?.id,
    );
    if (p != null) setState(() => _racineSelectionnee = p);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final r = _racineSelectionnee;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: const Text('Livret de famille')),
      body: _chargement
          ? const Center(child: CircularProgressIndicator())
          : _toutesPersonnes.isEmpty
          ? const MBEmptyState(
              icon: Icons.menu_book_rounded,
              title: 'L\'arbre est vide',
              message: 'Ajoutez des membres pour créer le livret.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                MBSpace.page,
                MBSpace.sm,
                MBSpace.page,
                MBSpace.xxl,
              ),
              children: [
                Text(
                  'Un document à imprimer ou à partager : chaque membre avec ses dates, '
                  'ses unions et ses enfants, et un index des noms.',
                  style: MBText.body.copyWith(color: MBColors.textSecondary),
                ),
                const SizedBox(height: MBSpace.lg),
                MBFormSection(
                  icon: Icons.person_pin_rounded,
                  title: 'Personne de départ',
                  children: [
                    MBCard(
                      onTap: _choisirRacine,
                      color: c.bgMuted,
                      padding: const EdgeInsets.all(MBSpace.md),
                      child: Row(
                        children: [
                          MBAvatar(
                            initials: r == null ? '?' : PersonneUi.initiales(r),
                            photo: r == null ? null : PersonneUi.photo(r),
                            size: 44,
                            background: MBColors.surface,
                          ),
                          const SizedBox(width: MBSpace.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r?.nomComplet ?? 'Choisir', style: MBText.title),
                                if (r != null)
                                  Text(
                                    PersonneUi.dates(r) ?? 'Date inconnue',
                                    style: MBText.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                          Icon(Icons.swap_horiz_rounded, color: c.primary),
                        ],
                      ),
                    ),
                    const SizedBox(height: MBSpace.sm),
                    Text(
                      '${_toutesPersonnes.length} membres seront inclus.',
                      style: MBText.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: MBSpace.xl),
                FilledButton.icon(
                  onPressed: _occupe ? null : () => _action(LivretExportService.exporterPdf),
                  icon: _occupe
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.picture_as_pdf_rounded),
                  label: const Text('Créer le PDF'),
                ),
                const SizedBox(height: MBSpace.md),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _occupe
                            ? null
                            : () => _action((html) async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => LivretWebViewScreen(
                                      title: 'Aperçu du livret',
                                      htmlContent: html,
                                    ),
                                  ),
                                );
                              }),
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('Aperçu'),
                      ),
                    ),
                    const SizedBox(width: MBSpace.md),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _occupe ? null : () => _action(LivretExportService.exporterHtml),
                        icon: const Icon(Icons.share_rounded),
                        label: const Text('Page web'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

class LivretWebViewScreen extends StatelessWidget {
  final String title;
  final String htmlContent;

  const LivretWebViewScreen({super.key, required this.title, required this.htmlContent});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: WebViewWidget(
        controller: WebViewController()
          ..loadRequest(
            Uri.parse('data:text/html;charset=utf-8,${Uri.encodeComponent(htmlContent)}'),
          ),
      ),
    );
  }
}
