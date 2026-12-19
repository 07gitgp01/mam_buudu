import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/mb_theme.dart';
import '../widgets/mb/mb_components.dart';
import '../models/photo.dart';
import '../services/api_service.dart';
import '../services/photo_service.dart';

/// Album photo d'une personne (équivalent des albums par personne côté web,
/// consommé via GET/POST/PATCH/DELETE /api/photos).
class PersonAlbumScreen extends StatefulWidget {
  final String personneId;
  final String personneNom;

  const PersonAlbumScreen({super.key, required this.personneId, required this.personneNom});

  @override
  State<PersonAlbumScreen> createState() => _PersonAlbumScreenState();
}

class _PersonAlbumScreenState extends State<PersonAlbumScreen> {
  final PhotoService _photoService = PhotoService();
  List<Photo> _photos = [];
  bool _isLoading = true;
  bool _isUploading = false;
  bool _canEdit = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final canEdit = await ApiService.userCanEdit();
    final photos = await _photoService.getAlbum(widget.personneId);
    if (!mounted) return;
    setState(() {
      _photos = photos;
      _canEdit = canEdit;
      _isLoading = false;
    });
  }

  Future<void> _addPhoto() async {
    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;

    final caption = await _promptCaption();
    if (!mounted) return;

    setState(() => _isUploading = true);
    final photo = await _photoService.addPhoto(
      personneId: widget.personneId,
      file: File(picked.path),
      caption: caption,
    );
    if (!mounted) return;
    setState(() => _isUploading = false);

    if (photo != null) {
      setState(() => _photos.insert(0, photo));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Erreur lors de l\'ajout de la photo'),
          backgroundColor: MBColors.error,
        ),
      );
    }
  }

  Future<String?> _promptCaption() async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Légende (optionnel)'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Ajouter une légende...'),
          maxLines: 2,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Passer')),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }

  Future<void> _deletePhoto(Photo photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la photo'),
        content: const Text('Cette action est irréversible.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final success = await _photoService.deletePhoto(photo.id);
    if (success && mounted) {
      setState(() => _photos.removeWhere((p) => p.id == photo.id));
    }
  }

  void _openPhoto(Photo photo) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            actions: [
              if (_canEdit)
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    Navigator.pop(context);
                    _deletePhoto(photo);
                  },
                ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: InteractiveViewer(
                  child: Center(
                    child: CachedNetworkImage(imageUrl: photo.url, fit: BoxFit.contain),
                  ),
                ),
              ),
              if (photo.caption != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(photo.caption!, style: const TextStyle(color: Colors.white70)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: Text('Album de ${widget.personneNom}')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _photos.isEmpty
          ? MBEmptyState(
              icon: Icons.photo_library_outlined,
              title: 'Aucune photo dans cet album',
              message: _canEdit
                  ? 'Ajoutez des photos de ${widget.personneNom} : portraits, fêtes, documents…'
                  : 'Les photos ajoutées par la famille apparaîtront ici.',
              actionLabel: _canEdit ? 'Ajouter une photo' : null,
              onAction: _canEdit ? _addPhoto : null,
            )
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, 96),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemCount: _photos.length,
              itemBuilder: (context, index) {
                final photo = _photos[index];
                return InkWell(
                  onTap: () => _openPhoto(photo),
                  borderRadius: BorderRadius.circular(MBRadius.md),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(MBRadius.md),
                    child: CachedNetworkImage(
                      imageUrl: photo.url,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(color: c.bgMuted),
                      errorWidget: (_, __, ___) => Container(
                        color: c.bgMuted,
                        child: Icon(Icons.broken_image_outlined, color: c.primary),
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: _canEdit && _photos.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _isUploading ? null : _addPhoto,
              icon: _isUploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.add_a_photo_outlined),
              label: Text(_isUploading ? 'Envoi…' : 'Ajouter'),
            )
          : null,
    );
  }
}
