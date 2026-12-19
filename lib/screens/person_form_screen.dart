import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/personne.dart';
import '../models/date_partielle.dart';
import '../widgets/date_partielle_picker.dart';
import '../widgets/photo_picker.dart';
import '../widgets/mb/mb_components.dart';
import '../theme/mb_theme.dart';
import '../services/notification_service.dart';
import '../services/arbre_service.dart';
import '../services/api_service.dart';

// import '../services/notification_local_service.dart';

class PersonFormScreen extends StatefulWidget {
  final Personne? personne;

  const PersonFormScreen({super.key, this.personne});

  @override
  State<PersonFormScreen> createState() => _PersonFormScreenState();
}

class _PersonFormScreenState extends State<PersonFormScreen> {
  // final NotificationLocalService _notificationService = NotificationLocalService();
  final Uuid _uuid = const Uuid();
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nomNaissanceController;
  late TextEditingController _nomUsageController;
  late TextEditingController _prenomsController;
  late TextEditingController _lieuNaissanceController;
  late TextEditingController _lieuDecesController;
  late TextEditingController _biographieController;
  late TextEditingController _notesController;

  String? _sexe;
  DatePartielle? _dateNaissance;
  DatePartielle? _dateDeces;
  String? _photoPath;
  bool _isDecede = false;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
  }

  void _initializeControllers() {
    final personne = widget.personne;

    _nomNaissanceController = TextEditingController(text: personne?.nomNaissance ?? '');
    _nomUsageController = TextEditingController(text: personne?.nomUsage ?? '');
    _prenomsController = TextEditingController(text: personne?.prenoms ?? '');
    _lieuNaissanceController = TextEditingController(text: personne?.lieuNaissance ?? '');
    _lieuDecesController = TextEditingController(text: personne?.lieuDeces ?? '');
    _biographieController = TextEditingController(text: personne?.biographie ?? '');
    _notesController = TextEditingController(text: personne?.notes ?? '');

    _sexe = personne?.sexe;
    _dateNaissance = personne?.dateNaissance;
    _dateDeces = personne?.dateDeces;
    _photoPath = personne?.photoPath;
    _isDecede = personne?.dateDeces != null;
  }

  @override
  void dispose() {
    _nomNaissanceController.dispose();
    _nomUsageController.dispose();
    _prenomsController.dispose();
    _lieuNaissanceController.dispose();
    _lieuDecesController.dispose();
    _biographieController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final edition = widget.personne != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(edition ? 'Modifier le membre' : 'Nouveau membre'),
        actions: [
          if (edition)
            IconButton(
              onPressed: _deletePersonne,
              icon: const Icon(Icons.delete_outline_rounded, color: MBColors.error),
              tooltip: 'Supprimer',
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(MBSpace.page, 8, MBSpace.page, 12),
        child: FilledButton.icon(
          onPressed: _isLoading ? null : _savePersonne,
          icon: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.check_rounded),
          label: Text(edition ? 'Enregistrer les modifications' : 'Ajouter à l\'arbre'),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, 8, MBSpace.page, 24),
          children: [
            // ── Photo ───────────────────────────────────────────
            Center(
              child: PhotoPicker(
                initialImagePath: _photoPath,
                onImageSelected: (path) => setState(() => _photoPath = path),
                size: 112,
              ),
            ),
            const SizedBox(height: 6),
            Center(child: Text('Touchez pour ajouter une photo', style: MBText.bodySmall)),
            const SizedBox(height: MBSpace.xl),

            // ── Identité ────────────────────────────────────────
            _Section(
              icon: Icons.badge_outlined,
              title: 'Identité',
              subtitle: 'Le prénom ou le nom suffit.',
              children: [
                TextFormField(
                  controller: _prenomsController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Prénom(s)',
                    hintText: 'ex. Fatoumata',
                  ),
                  validator: (_) => _nomOuPrenom(),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nomNaissanceController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Nom de naissance',
                    hintText: 'ex. Kaboré',
                  ),
                  validator: (_) => _nomOuPrenom(),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nomUsageController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Nom d\'usage (facultatif)',
                    hintText: 'Nom d\'épouse, surnom…',
                  ),
                ),
                const SizedBox(height: 16),
                Text('Sexe', style: MBText.title),
                const SizedBox(height: 8),
                SegmentedButton<String?>(
                  segments: const [
                    ButtonSegment(value: 'M', label: Text('Homme')),
                    ButtonSegment(value: 'F', label: Text('Femme')),
                    ButtonSegment(value: 'X', label: Text('Autre')),
                  ],
                  selected: {_sexe},
                  emptySelectionAllowed: true,
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => setState(() => _sexe = v.isEmpty ? null : v.first),
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: c.bgMuted,
                    selectedForegroundColor: c.primaryDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: MBSpace.lg),

            // ── Naissance ───────────────────────────────────────
            _Section(
              icon: Icons.cake_outlined,
              title: 'Naissance',
              children: [
                DatePartiellePicker(
                  initialValue: _dateNaissance,
                  onChanged: (date) => setState(() => _dateNaissance = date),
                  hintText: 'Date de naissance',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _lieuNaissanceController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Lieu de naissance (facultatif)',
                    hintText: 'ex. Bobo-Dioulasso',
                    prefixIcon: Icon(Icons.place_outlined),
                  ),
                ),
              ],
            ),
            const SizedBox(height: MBSpace.lg),

            // ── Décès ───────────────────────────────────────────
            _Section(
              icon: Icons.local_florist_outlined,
              title: 'Décès',
              trailing: Switch(
                value: _isDecede,
                onChanged: (value) => setState(() {
                  _isDecede = value;
                  if (!_isDecede) {
                    _dateDeces = null;
                    _lieuDecesController.clear();
                  }
                }),
              ),
              subtitle: _isDecede ? null : 'Activez si la personne est décédée.',
              children: [
                if (_isDecede) ...[
                  DatePartiellePicker(
                    initialValue: _dateDeces,
                    onChanged: (date) => setState(() => _dateDeces = date),
                    hintText: 'Date de décès',
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _lieuDecesController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Lieu de décès (facultatif)',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: MBSpace.lg),

            // ── Histoire ────────────────────────────────────────
            _Section(
              icon: Icons.menu_book_outlined,
              title: 'Son histoire',
              subtitle: 'Métier, faits marquants, souvenirs transmis…',
              children: [
                TextFormField(
                  controller: _biographieController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Biographie',
                    alignLabelWithHint: true,
                  ),
                  maxLines: 6,
                  minLines: 3,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notesController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Notes (facultatif)',
                    alignLabelWithHint: true,
                  ),
                  maxLines: 4,
                  minLines: 2,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String? _nomOuPrenom() {
    if (_nomNaissanceController.text.trim().isEmpty && _prenomsController.text.trim().isEmpty) {
      return 'Indiquez au moins le prénom ou le nom';
    }
    return null;
  }

  Future<void> _savePersonne() async {
    if (!_formKey.currentState!.validate()) return;

    final canEdit = await ApiService.userCanEdit();
    if (!canEdit) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Accès refusé : seuls les gestionnaires et administrateurs peuvent modifier les données.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Validation supplémentaire
      if (_nomNaissanceController.text.trim().isEmpty && _prenomsController.text.trim().isEmpty) {
        throw Exception('Le nom de naissance ou les prénoms sont obligatoires');
      }

      final personne = Personne(
        id: widget.personne?.id ?? _uuid.v4(),
        nomNaissance: _nomNaissanceController.text.trim().isEmpty
            ? null
            : _nomNaissanceController.text.trim(),
        nomUsage: _nomUsageController.text.trim().isEmpty ? null : _nomUsageController.text.trim(),
        prenoms: _prenomsController.text.trim().isEmpty ? null : _prenomsController.text.trim(),
        sexe: _sexe,
        dateNaissance: _dateNaissance,
        lieuNaissance: _lieuNaissanceController.text.trim().isEmpty
            ? null
            : _lieuNaissanceController.text.trim(),
        dateDeces: _isDecede ? _dateDeces : null,
        lieuDeces: _isDecede
            ? _lieuDecesController.text.trim().isEmpty
                  ? null
                  : _lieuDecesController.text.trim()
            : null,
        biographie: _biographieController.text.trim().isEmpty
            ? null
            : _biographieController.text.trim(),
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        photoPath: _photoPath,
        createdAt: widget.personne?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // En ligne d'abord : la personne part au serveur, puis le cache est mis à jour.
      if (widget.personne == null) {
        await ArbreService().creerPersonne(personne);
        _showSuccessSnackBar('Personne créée avec succès !');
      } else {
        await ArbreService().modifierPersonne(personne);
        _showSuccessSnackBar('Personne mise à jour avec succès !');
      }

      if (mounted) {
        // Retourner l'ID de la personne créée/modifiée
        Navigator.pop(context, personne.id);
      }
    } catch (e) {
      _showErrorSnackBar(e is ArbreException ? e.message : 'Erreur lors de la sauvegarde: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showSuccessSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'OK',
            textColor: Colors.white,
            onPressed: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            },
          ),
        ),
      );
    }
  }

  Future<void> _deletePersonne() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: const Text(
          'Êtes-vous sûr de vouloir supprimer cette personne ? Cette action est irréversible.',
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

    if (confirmed == true && widget.personne != null) {
      try {
        await ArbreService().supprimerPersonne(widget.personne!.id);
        NotificationService.showSuccess('Personne supprimée avec succès !');
        if (mounted) {
          Navigator.pop(context, true);
        }
      } catch (e) {
        NotificationService.showError('Erreur lors de la suppression: $e');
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

/// Bloc de formulaire : carte blanche avec titre et icône.
class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;

  const _Section({
    required this.icon,
    required this.title,
    required this.children,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return MBCard(
      padding: const EdgeInsets.all(MBSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: c.bgMuted,
                  borderRadius: BorderRadius.circular(MBRadius.md),
                ),
                child: Icon(icon, color: c.primary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: MBText.h3),
                    if (subtitle != null) Text(subtitle!, style: MBText.bodySmall),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          if (children.isNotEmpty) ...[const SizedBox(height: MBSpace.lg), ...children],
        ],
      ),
    );
  }
}
