import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/family_story.dart';
import '../services/api_service.dart';
import '../services/family_story_service.dart';
import '../widgets/family_story_widgets.dart';
import '../theme/mb_theme.dart';
import '../widgets/mb/mb_components.dart';
import 'package:intl/intl.dart';
import 'audio_story_recorder_screen.dart';

/// Écran principal des stories familiales
class FamilyStoriesScreen extends StatefulWidget {
  const FamilyStoriesScreen({super.key});

  @override
  State<FamilyStoriesScreen> createState() => _FamilyStoriesScreenState();
}

enum _Filtre { toutes, photos, videos, audio }

/// Stories et souvenirs (maquette « Stories & Memories ») : recherche,
/// filtres par type, invitation à enregistrer un aîné, fil de cartes,
/// bouton « Partager un souvenir ».
class _FamilyStoriesScreenState extends State<FamilyStoriesScreen> {
  final FamilyStoryService _storyService = FamilyStoryService();
  StreamSubscription<List<FamilyStory>>? _sub;
  List<FamilyStory> _stories = [];
  bool _isLoading = true;
  _Filtre _filtre = _Filtre.toutes;
  String _recherche = '';
  String? _monId;
  bool _lectureSeule = false;

  @override
  void initState() {
    super.initState();
    // Écouter avant l'initialisation : le stream est broadcast.
    _sub = _storyService.storiesStream.listen((stories) {
      if (mounted) setState(() => _stories = stories);
    });
    _initializeStories();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _initializeStories() async {
    _monId = await ApiService.getCurrentUserId();
    _lectureSeule = await ApiService.isViewonly();
    try {
      await _storyService.initialize();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Impossible de charger les stories : $e')));
      }
    }
    if (mounted) {
      setState(() {
        _stories = _storyService.stories;
        _isLoading = false;
      });
    }
  }

  List<FamilyStory> get _visibles {
    final q = _recherche.trim().toLowerCase();
    final liste = _stories.where((s) {
      final okType = switch (_filtre) {
        _Filtre.toutes => true,
        _Filtre.photos => s.mediaType == StoryMediaType.photo,
        _Filtre.videos => s.mediaType == StoryMediaType.video,
        _Filtre.audio => s.mediaType == StoryMediaType.audio,
      };
      if (!okType) return false;
      if (q.isEmpty) return true;
      return s.caption.toLowerCase().contains(q) ||
          s.creatorName.toLowerCase().contains(q) ||
          (s.tag ?? '').toLowerCase().contains(q);
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return liste;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final visibles = _visibles;
    return Scaffold(
      appBar: const MBTopBar(section: 'Stories'),
      floatingActionButton: _lectureSeule
          ? null
          : FloatingActionButton.extended(
              onPressed: _showCreateStoryOptions,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Partager un souvenir'),
            ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refreshStories,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(MBSpace.page, 4, MBSpace.page, 110),
                children: [
                  Row(
                    children: [
                      MBPill(
                        label: 'Archives de la famille',
                        icon: Icons.inventory_2_outlined,
                        color: MBColors.terre,
                        background: MBColors.terreBg,
                        dense: true,
                      ),
                      const Spacer(),
                      MBPill(
                        label: '${_stories.length} souvenir${_stories.length > 1 ? 's' : ''}',
                        dense: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Récits, photos et voix de la famille', style: MBText.display),
                  const SizedBox(height: 14),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Rechercher un souvenir, une personne…',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                    onChanged: (v) => setState(() => _recherche = v),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      children: [
                        for (final (f, l, i) in [
                          (_Filtre.toutes, 'Toutes', Icons.auto_awesome_rounded),
                          (_Filtre.audio, 'Récits audio', Icons.mic_none_rounded),
                          (_Filtre.photos, 'Photos', Icons.photo_outlined),
                          (_Filtre.videos, 'Vidéos', Icons.videocam_outlined),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              selected: _filtre == f,
                              onSelected: (_) => setState(() => _filtre = f),
                              showCheckmark: false,
                              avatar: Icon(
                                i,
                                size: 16,
                                color: _filtre == f ? Colors.white : c.primaryDark,
                              ),
                              label: Text(l),
                              labelStyle: MBText.label.copyWith(
                                color: _filtre == f ? Colors.white : MBColors.textPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (!_lectureSeule) ...[
                    _AppelAine(onRecord: _enregistrerAudio),
                    const SizedBox(height: 20),
                  ],
                  if (visibles.isEmpty)
                    MBCard(
                      child: MBEmptyState(
                        icon: Icons.auto_stories_rounded,
                        title: _stories.isEmpty
                            ? 'Aucun souvenir pour le moment'
                            : 'Aucun souvenir ne correspond',
                        message: _stories.isEmpty
                            ? 'Partagez une photo, une vidéo ou la voix d\'un aîné.'
                            : 'Essayez un autre mot ou un autre filtre.',
                        actionLabel: _stories.isEmpty && !_lectureSeule
                            ? 'Partager un souvenir'
                            : null,
                        onAction: _showCreateStoryOptions,
                      ),
                    )
                  else
                    for (final s in visibles) ...[
                      _CarteStory(
                        story: s,
                        estAMoi: s.creatorId == _monId,
                        onOpen: () => _viewStory(s),
                        onReact: _lectureSeule
                            ? null
                            : () {
                                HapticFeedback.lightImpact();
                                _storyService.addReaction(s.id, '❤️');
                              },
                        onDelete: () => _supprimer(s),
                      ),
                      const SizedBox(height: 16),
                    ],
                ],
              ),
            ),
    );
  }

  Future<void> _supprimer(FamilyStory s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce souvenir ?'),
        content: const Text('Il ne sera plus visible par la famille.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: MBColors.error),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok == true) await _storyService.deleteStory(s.id);
  }

  void _enregistrerAudio() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const AudioStoryRecorderScreen()),
  ).then((_) => _refreshStories());

  void _viewStory(FamilyStory story) async {
    await _storyService.markStoryAsViewed(story.id);
    if (!mounted) return;
    final liste = _visibles;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StoryViewer(
          stories: liste,
          initialIndex: liste.indexWhere((s) => s.id == story.id).clamp(0, liste.length),
        ),
      ),
    );
  }

  void _showCreateStoryOptions() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        final c = ctx.mb;
        Widget tuile(IconData i, String t, String st, Color col, VoidCallback onTap) => Expanded(
          child: MBCard(
            onTap: () {
              Navigator.pop(ctx);
              onTap();
            },
            color: col.withValues(alpha: 0.08),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: col,
                  child: Icon(i, color: Colors.white, size: 20),
                ),
                const SizedBox(height: 10),
                Text(t, style: MBText.title),
                Text(st, style: MBText.bodySmall.copyWith(fontSize: 11)),
              ],
            ),
          ),
        );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(MBSpace.page, 0, MBSpace.page, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Partager un souvenir', style: MBText.h2),
                Text('Il sera visible par votre famille.', style: MBText.bodySmall),
                const SizedBox(height: 16),
                Row(
                  children: [
                    tuile(
                      Icons.mic_rounded,
                      'Récit audio',
                      'Enregistrer une voix',
                      MBColors.terre,
                      _enregistrerAudio,
                    ),
                    const SizedBox(width: 10),
                    tuile(
                      Icons.photo_camera_outlined,
                      'Photo',
                      'Prendre une photo',
                      c.primary,
                      _takePhoto,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    tuile(
                      Icons.photo_library_outlined,
                      'Galerie',
                      'Choisir une photo',
                      c.primaryDark,
                      _pickPhotoFromGallery,
                    ),
                    const SizedBox(width: 10),
                    tuile(
                      Icons.videocam_outlined,
                      'Vidéo',
                      'Choisir une vidéo',
                      MBColors.pink,
                      _recordVideo,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _takePhoto() async {
    final mediaUrl = await _storyService.takePhoto();
    if (mediaUrl != null) _navigateToStoryCreation(mediaUrl, StoryMediaType.photo);
  }

  Future<void> _recordVideo() async {
    final mediaUrl = await _storyService.pickVideo();
    if (mediaUrl != null) _navigateToStoryCreation(mediaUrl, StoryMediaType.video);
  }

  Future<void> _pickPhotoFromGallery() async {
    final mediaUrl = await _storyService.pickPhotoFromGallery();
    if (mediaUrl != null) _navigateToStoryCreation(mediaUrl, StoryMediaType.photo);
  }

  void _navigateToStoryCreation(String mediaUrl, StoryMediaType mediaType) {
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateStoryScreen(mediaUrl: mediaUrl, mediaType: mediaType),
      ),
    ).then((_) => _refreshStories());
  }

  Future<void> _refreshStories() async {
    await _storyService.refresh();
  }
}

/// Bandeau vert « Un aîné a une histoire à raconter ? » (maquette).
class _AppelAine extends StatelessWidget {
  final VoidCallback onRecord;
  const _AppelAine({required this.onRecord});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [c.primaryDark, c.primary]),
        borderRadius: BorderRadius.circular(MBRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(MBRadius.lg),
                ),
                child: const Icon(Icons.record_voice_over_outlined, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Un aîné a une histoire à raconter ?',
                        style: MBText.title.copyWith(color: Colors.white)),
                    Text('Enregistrez sa voix avant qu\'elle ne se perde.',
                        style: MBText.bodySmall.copyWith(color: Colors.white70)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRecord,
            style: FilledButton.styleFrom(
              backgroundColor: MBColors.terreBg,
              foregroundColor: MBColors.terre,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            icon: const Icon(Icons.mic_rounded, size: 18),
            label: const Text('Enregistrer un récit'),
          ),
        ],
      ),
    );
  }
}

class _CarteStory extends StatelessWidget {
  final FamilyStory story;
  final bool estAMoi;
  final VoidCallback onOpen;
  final VoidCallback? onReact;
  final VoidCallback onDelete;

  const _CarteStory({
    required this.story,
    required this.estAMoi,
    required this.onOpen,
    required this.onReact,
    required this.onDelete,
  });

  String _ago(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes.clamp(1, 59)} min';
    if (diff.inHours < 24) return 'il y a ${diff.inHours} h';
    if (diff.inDays == 1) return 'hier';
    if (diff.inDays < 7) return 'il y a ${diff.inDays} jours';
    return DateFormat('d MMM yyyy', 'fr_FR').format(d);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final nom = story.creatorName.trim().isEmpty ? 'Un membre' : story.creatorName.trim();
    final ini = nom.split(RegExp(r'\s+')).take(2).map((s) => s.isEmpty ? '' : s[0]).join();
    final reactions = story.apiReactionsCount ?? story.reactions.length;
    final commentaires = story.apiCommentsCount ?? story.comments.length;

    return MBCard(
      onTap: onOpen,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MBAvatar(
                initials: ini.toUpperCase(),
                photo: story.creatorAvatar,
                size: 42,
                ring: true,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            nom,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MBText.title,
                          ),
                        ),
                        if (!story.isViewed && !estAMoi) ...[
                          const SizedBox(width: 6),
                          MBPill(label: 'Nouveau', dense: true),
                        ],
                      ],
                    ),
                    Text(_ago(story.createdAt), style: MBText.bodySmall.copyWith(fontSize: 11)),
                  ],
                ),
              ),
              if (estAMoi)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded, color: MBColors.textSecondary),
                  onSelected: (_) => onDelete(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Supprimer', style: TextStyle(color: MBColors.error)),
                    ),
                  ],
                ),
            ],
          ),
          if ((story.tag ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            MBPill(
              label: story.tag!,
              icon: Icons.sell_outlined,
              dense: true,
              color: MBColors.terre,
              background: MBColors.terreSoft,
            ),
          ],
          if (story.caption.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              story.caption,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: MBText.h3.copyWith(fontWeight: FontWeight.w500, fontSize: 15),
            ),
          ],
          const SizedBox(height: 12),
          _Media(story: story),
          const SizedBox(height: 12),
          Row(
            children: [
              _Bouton(
                icon: reactions > 0 ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                label: '$reactions',
                couleur: reactions > 0 ? MBColors.pink : null,
                onTap: onReact,
              ),
              const SizedBox(width: 8),
              _Bouton(
                icon: Icons.chat_bubble_outline_rounded,
                label: '$commentaires',
                onTap: onOpen,
              ),
              const Spacer(),
              if (story.viewCount > 0)
                Row(
                  children: [
                    const Icon(Icons.visibility_outlined, size: 16, color: MBColors.textMuted),
                    const SizedBox(width: 4),
                    Text('${story.viewCount}', style: MBText.bodySmall),
                  ],
                ),
              const SizedBox(width: 10),
              Text('Ouvrir', style: MBText.label.copyWith(color: c.primary)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Media extends StatelessWidget {
  final FamilyStory story;
  const _Media({required this.story});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    if (story.mediaType == StoryMediaType.photo) {
      Widget erreur(BuildContext _, Object _, StackTrace? _) => Container(
        color: c.bgMuted,
        child: Icon(Icons.broken_image_outlined, color: c.primary),
      );
      return ClipRRect(
        borderRadius: BorderRadius.circular(MBRadius.xl),
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: story.mediaUrl.startsWith('http')
              ? Image.network(story.mediaUrl, fit: BoxFit.cover, errorBuilder: erreur)
              : Image.file(File(story.mediaUrl), fit: BoxFit.cover, errorBuilder: erreur),
        ),
      );
    }
    final audio = story.mediaType == StoryMediaType.audio;
    // Récit audio ou vidéo : bandeau sombre façon lecteur (maquette).
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.night, borderRadius: BorderRadius.circular(MBRadius.xl)),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: c.primary,
            child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 26,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 22; i++)
                        Expanded(
                          child: Center(
                            child: Container(
                              width: 3,
                              height: 6.0 + ((i * 7) % 11) * 1.8,
                              decoration: BoxDecoration(
                                color: i < 8 ? c.primaryLight : Colors.white24,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  audio ? 'Récit audio · touchez pour écouter' : 'Vidéo · touchez pour lire',
                  style: MBText.bodySmall.copyWith(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(audio ? Icons.graphic_eq_rounded : Icons.videocam_rounded, color: c.primaryLight),
        ],
      ),
    );
  }
}

class _Bouton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? couleur;
  final VoidCallback? onTap;
  const _Bouton({required this.icon, required this.label, this.couleur, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.mb.primaryBg,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            children: [
              Icon(icon, size: 18, color: couleur ?? MBColors.textSecondary),
              const SizedBox(width: 5),
              Text(label, style: MBText.label),
            ],
          ),
        ),
      ),
    );
  }
}

/// Écran de création de story
class CreateStoryScreen extends StatefulWidget {
  final String mediaUrl;
  final StoryMediaType mediaType;

  const CreateStoryScreen({super.key, required this.mediaUrl, required this.mediaType});

  @override
  State<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _CreateStoryScreenState extends State<CreateStoryScreen> {
  final FamilyStoryService _storyService = FamilyStoryService();
  final TextEditingController _captionController = TextEditingController();
  StoryFilter _selectedFilter = StoryFilter.none;
  StoryPrivacy _privacy = StoryPrivacy.family;
  String _selectedTag = StoryTags.values.first;
  bool _isCreating = false;

  List<Map<String, dynamic>> _membres = [];
  List<String>? _notifyUserIds; // null = toute la famille

  @override
  void initState() {
    super.initState();
    _loadMembres();
  }

  Future<void> _loadMembres() async {
    try {
      final myId = await ApiService.getCurrentUserId();
      final membres = await ApiService.getFamilleMembers();
      membres.removeWhere((m) {
        final user = m['user'] as Map?;
        return user != null && user['id'] == myId;
      });
      if (mounted) setState(() => _membres = membres);
    } catch (_) {
      // Silencieux : le sélecteur de destinataires reste sur "Tous".
    }
  }

  String _nomMembre(Map<String, dynamic> membre) {
    final user = Map<String, dynamic>.from(membre['user'] as Map);
    return '${user['prenom'] ?? ''} ${user['nom'] ?? ''}'.trim();
  }

  void _openDestinatairesPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Qui doit être notifié ?',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    value: _notifyUserIds == null,
                    onChanged: (_) => setSheetState(() => _notifyUserIds = null),
                    title: const Text('Toute la famille', style: TextStyle(color: Colors.white)),
                    activeColor: Colors.white,
                    checkColor: Colors.black,
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  const Divider(color: Colors.white24),
                  ...(_membres.map((m) {
                    final user = Map<String, dynamic>.from(m['user'] as Map);
                    final id = user['id'] as String;
                    final selected = _notifyUserIds?.contains(id) ?? false;
                    return CheckboxListTile(
                      value: selected,
                      onChanged: (checked) => setSheetState(() {
                        final current = List<String>.from(_notifyUserIds ?? []);
                        if (checked == true) {
                          current.add(id);
                        } else {
                          current.remove(id);
                        }
                        _notifyUserIds = current.isEmpty ? null : current;
                      }),
                      title: Text(_nomMembre(m), style: const TextStyle(color: Colors.white)),
                      activeColor: Colors.white,
                      checkColor: Colors.black,
                      controlAffinity: ListTileControlAffinity.leading,
                    );
                  })),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {});
                        Navigator.pop(context);
                      },
                      child: const Text('Valider'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Créer une story'),
        actions: [
          if (_isCreating)
            const Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
            )
          else
            TextButton(
              onPressed: _createStory,
              child: const Text(
                'Partager',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Aperçu du média
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(color: Colors.black),
              child: _buildMediaPreview(),
            ),
          ),

          // Options de création
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.black,
              border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.1))),
            ),
            child: Column(
              children: [
                // Caption
                TextField(
                  controller: _captionController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Ajouter une légende...',
                    hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                  maxLines: 3,
                ),

                const SizedBox(height: 16),

                // Filtres
                Row(
                  children: [
                    Text(
                      'Filtre:',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: StoryFilter.values.map((filter) {
                            final isSelected = _selectedFilter == filter;
                            return GestureDetector(
                              onTap: () => setState(() => _selectedFilter = filter),
                              child: Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  _getFilterName(filter),
                                  style: TextStyle(
                                    color: isSelected ? Colors.black : Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Confidentialité
                Row(
                  children: [
                    Text(
                      'Visibilité:',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Row(
                        children: StoryPrivacy.values.map((privacy) {
                          final isSelected = _privacy == privacy;
                          return GestureDetector(
                            onTap: () => setState(() => _privacy = privacy),
                            child: Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                _getPrivacyName(privacy),
                                style: TextStyle(
                                  color: isSelected ? Colors.black : Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Tag
                Row(
                  children: [
                    Text(
                      'Tag:',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: StoryTags.values.map((tag) {
                            final isSelected = _selectedTag == tag;
                            return GestureDetector(
                              onTap: () => setState(() => _selectedTag = tag),
                              child: Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? StoryTags.colorFor(tag)
                                      : Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  tag,
                                  style: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.9),
                                    fontSize: 12,
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Destinataires
                GestureDetector(
                  onTap: _openDestinatairesPicker,
                  child: Row(
                    children: [
                      Icon(
                        Icons.notifications_outlined,
                        size: 18,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _notifyUserIds == null
                            ? 'Notifier : toute la famille'
                            : 'Notifier : ${_notifyUserIds!.length} membre${_notifyUserIds!.length > 1 ? 's' : ''}',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaPreview() {
    if (widget.mediaType == StoryMediaType.photo) {
      return Image.file(File(widget.mediaUrl), fit: BoxFit.contain);
    }

    final isAudio = widget.mediaType == StoryMediaType.audio;
    return Container(
      color: Colors.black,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(isAudio ? Icons.mic : Icons.videocam, color: Colors.white, size: 64),
          const SizedBox(height: 16),
          Text(
            isAudio ? 'Message vocal' : 'Vidéo',
            style: const TextStyle(color: Colors.white, fontSize: 18),
          ),
        ],
      ),
    );
  }

  Future<void> _createStory() async {
    if (_captionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez ajouter une légende'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isCreating = true;
    });

    try {
      // Appliquer le filtre si nécessaire
      final processedMediaUrl = await _storyService.applyFilter(widget.mediaUrl, _selectedFilter);

      final story = await _storyService.createStory(
        mediaUrl: processedMediaUrl,
        mediaType: widget.mediaType,
        caption: _captionController.text.trim(),
        privacy: _privacy,
        filter: _selectedFilter,
        tag: _selectedTag,
        notifyUserIds: _notifyUserIds,
      );

      if (story != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Story créée avec succès !'), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de la création: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCreating = false;
        });
      }
    }
  }

  String _getFilterName(StoryFilter filter) {
    switch (filter) {
      case StoryFilter.none:
        return 'Aucun';
      case StoryFilter.vintage:
        return 'Vintage';
      case StoryFilter.blackAndWhite:
        return 'NB';
      case StoryFilter.sepia:
        return 'Sépia';
      case StoryFilter.warm:
        return 'Chaud';
      case StoryFilter.cool:
        return 'Froid';
      case StoryFilter.familyGold:
        return 'Or Famille';
      case StoryFilter.nostalgia:
        return 'Nostalgie';
    }
  }

  String _getPrivacyName(StoryPrivacy privacy) {
    switch (privacy) {
      case StoryPrivacy.family:
        return 'Famille';
      case StoryPrivacy.custom:
        return 'Personnalisé';
      case StoryPrivacy.private:
        return 'Privé';
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }
}
