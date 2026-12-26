import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/api_service.dart';
import '../../services/arbre_service.dart';
import '../../theme/mb_theme.dart';
import '../../widgets/mb/mb_components.dart';

/// Export et import de l'arbre au format GEDCOM, le format standard des
/// logiciels de généalogie (mêmes fonctions que sur le web).
class GedcomScreen extends StatefulWidget {
  const GedcomScreen({super.key});

  @override
  State<GedcomScreen> createState() => _GedcomScreenState();
}

class _GedcomScreenState extends State<GedcomScreen> {
  bool _export = false;
  bool _import = false;
  // L'import n'est proposé qu'aux administrateurs et gestionnaires.
  bool _peutImporter = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      final role = prefs.getString('api_user_role');
      if (mounted) setState(() => _peutImporter = role == 'admin' || role == 'gestionnaire');
    });
  }

  void _message(String texte, {bool erreur = false}) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(texte), backgroundColor: erreur ? MBColors.error : null));
  }

  Future<void> _exporter() async {
    setState(() => _export = true);
    final contenu = await ApiService.exportGedcom();
    if (!mounted) return;
    if (contenu == null) {
      setState(() => _export = false);
      _message('Export impossible. Vérifiez votre connexion.', erreur: true);
      return;
    }
    final dossier = await getTemporaryDirectory();
    final date = DateTime.now().toIso8601String().substring(0, 10);
    final fichier = File('${dossier.path}/arbre-mam-buudu-$date.ged');
    await fichier.writeAsString(contenu);
    if (!mounted) return;
    setState(() => _export = false);
    await Share.shareXFiles([XFile(fichier.path)], text: 'Arbre généalogique (GEDCOM)');
  }

  Future<void> _importer() async {
    final choix = await FilePicker.platform.pickFiles(type: FileType.any);
    final chemin = choix?.files.single.path;
    if (chemin == null || !mounted) return;
    if (!RegExp(r'\.(ged|gedcom)$', caseSensitive: false).hasMatch(chemin)) {
      _message('Choisissez un fichier .ged', erreur: true);
      return;
    }
    setState(() => _import = true);
    final r = await ApiService.importGedcom(File(chemin));
    if (r.erreur == null) {
      try {
        await ArbreService().rafraichir();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _import = false);
    if (r.erreur != null) {
      _message(r.erreur!, erreur: true);
    } else {
      _message('${r.personnes} personnes et ${r.unions} unions importées.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: const Text('Exporter ou importer')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, MBSpace.xxl),
        children: [
          Text(
            'GEDCOM est le format commun des logiciels de généalogie. Il sert à garder une '
            'copie de l\'arbre ou à le reprendre ailleurs.',
            style: MBText.body.copyWith(color: MBColors.textSecondary),
          ),
          const SizedBox(height: MBSpace.lg),
          MBFormSection(
            icon: Icons.ios_share_rounded,
            title: 'Exporter l\'arbre',
            subtitle: 'Toutes les personnes et unions, dans un fichier .ged.',
            children: [
              FilledButton.icon(
                onPressed: _export ? null : _exporter,
                icon: _export
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.download_rounded),
                label: const Text('Exporter et partager'),
              ),
            ],
          ),
          if (_peutImporter) ...[
            const SizedBox(height: MBSpace.lg),
            MBFormSection(
              icon: Icons.upload_file_rounded,
              title: 'Importer un fichier',
              subtitle: 'Seulement sur un arbre encore vide, pour éviter les doublons.',
              children: [
                OutlinedButton.icon(
                  onPressed: _import ? null : _importer,
                  icon: _import
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.folder_open_rounded),
                  label: const Text('Choisir un fichier .ged'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
