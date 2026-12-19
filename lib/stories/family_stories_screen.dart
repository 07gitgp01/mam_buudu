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
          (s.titre ?? '').toLowerCase().contains(q) ||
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
                    Text(
                      'Un aîné a une histoire à raconter ?',
                      style: MBText.title.copyWith(color: Colors.white),
                    ),
                    Text(
                      'Enregistrez sa voix avant qu\'elle ne se perde.',
                      style: MBText.bodySmall.copyWith(color: Colors.white70),
                    ),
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
          if (story.titre?.isNotEmpty ?? false) ...[
            const SizedBox(height: 8),
            Text(story.titre!, style: MBText.h3),
          ],
          if (story.caption.isNotEmpty) ...[
            SizedBox(height: (story.titre?.isNotEmpty ?? false) ? 4 : 8),
            Text(
              story.caption,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: (story.titre?.isNotEmpty ?? false)
                  ? MBText.body.copyWith(color: MBColors.textSecondary)
                  : MBText.h3.copyWith(fontWeight: FontWeight.w500, fontSize: 15),
            ),
          ],
          // Récit écrit (sans média, possible depuis le web) : pas de lecteur.
          if (story.mediaType != StoryMediaType.text && story.mediaUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            _Media(story: story),
          ],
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

/// Partage d'un souvenir (photo, vidéo ou récit audio).
///
/// Mêmes champs que le web : titre facultatif, récit, thème. La story
/// reste dans les archives, sauf si on la veut éphémère (24 h).
class CreateStoryScreen extends StatefulWidget {
  final String mediaUrl;
  final StoryMediaType mediaType;

  const CreateStoryScreen({super.key, required this.mediaUrl, required this.mediaType});

  @override
  State<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _CreateStoryScreenState extends State<CreateStoryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titreCtrl = TextEditingController();
  final _recitCtrl = TextEditingController();
  String _tag = 'Souvenir';
  bool _ephemere = false;
  bool _envoi = false;

  List<Map<String, dynamic>> _membres = [];
  List<String>? _notifyUserIds; // null = toute la famille

  @override
  void initState() {
    super.initState();
    _chargerMembres();
  }

  @override
  void dispose() {
    _titreCtrl.dispose();
    _recitCtrl.dispose();
    super.dispose();
  }

  Future<void> _chargerMembres() async {
    try {
      final myId = await ApiService.getCurrentUserId();
      final membres = await ApiService.getFamilleMembers();
      membres.removeWhere((m) => (m['user'] as Map?)?['id'] == myId);
      if (mounted) setState(() => _membres = membres);
    } catch (_) {
      // Sans la liste, on notifie toute la famille.
    }
  }

  String _nomMembre(Map<String, dynamic> membre) {
    final user = Map<String, dynamic>.from(membre['user'] as Map);
    return '${user['prenom'] ?? ''} ${user['nom'] ?? ''}'.trim();
  }

  Future<void> _choisirDestinataires() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void maj(VoidCallback f) {
            setSheet(f);
            setState(() {});
          }

          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(MBSpace.page, 0, MBSpace.page, MBSpace.sm),
                  child: Text('Qui prévenir ?', style: MBText.h2),
                ),
                CheckboxListTile(
                  value: _notifyUserIds == null,
                  onChanged: (_) => maj(() => _notifyUserIds = null),
                  title: const Text('Toute la famille'),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final m in _membres)
                        Builder(
                          builder: (_) {
                            final id = (m['user'] as Map)['id'] as String;
                            return CheckboxListTile(
                              value: _notifyUserIds?.contains(id) ?? false,
                              onChanged: (v) => maj(() {
                                final l = List<String>.from(_notifyUserIds ?? []);
                                v == true ? l.add(id) : l.remove(id);
                                _notifyUserIds = l.isEmpty ? null : l;
                              }),
                              title: Text(_nomMembre(m)),
                              controlAffinity: ListTileControlAffinity.leading,
                            );
                          },
                        ),
                    ],
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(MBSpace.page),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Valider'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _partager() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _envoi = true);
    final story = await FamilyStoryService().createStory(
      mediaUrl: widget.mediaUrl,
      mediaType: widget.mediaType,
      caption: _recitCtrl.text.trim(),
      titre: _titreCtrl.text.trim(),
      tag: _tag,
      ephemere: _ephemere,
      notifyUserIds: _notifyUserIds,
    );
    if (!mounted) return;
    setState(() => _envoi = false);
    if (story == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Envoi impossible. Vérifiez votre connexion.'),
          backgroundColor: MBColors.error,
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Souvenir partagé')));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final nb = _notifyUserIds?.length;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: const Text('Partager un souvenir')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, MBSpace.xxl),
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(MBRadius.card), child: _apercu(c)),
            const SizedBox(height: MBSpace.lg),
            MBFormSection(
              icon: Icons.auto_stories_outlined,
              title: 'Votre récit',
              children: [
                TextFormField(
                  controller: _titreCtrl,
                  maxLength: 200,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Titre (facultatif)',
                    hintText: 'Ex : Le mariage de grand-père',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: MBSpace.md),
                TextFormField(
                  controller: _recitCtrl,
                  minLines: 4,
                  maxLines: 10,
                  maxLength: 5000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Racontez',
                    hintText: 'Qui, où, quand… ce dont vous vous souvenez.',
                    alignLabelWithHint: true,
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Écrivez quelques mots' : null,
                ),
              ],
            ),
            const SizedBox(height: MBSpace.lg),
            MBFormSection(
              icon: Icons.sell_outlined,
              title: 'Thème',
              children: [
                Wrap(
                  spacing: MBSpace.sm,
                  runSpacing: MBSpace.sm,
                  children: [
                    for (final t in StoryTags.values)
                      ChoiceChip(
                        label: Text(t),
                        selected: _tag == t,
                        showCheckmark: false,
                        selectedColor: StoryTags.colorFor(t),
                        onSelected: (_) => setState(() => _tag = t),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: MBSpace.lg),
            MBCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.notifications_none_rounded, color: c.primary),
                    title: const Text('Prévenir'),
                    subtitle: Text(
                      nb == null ? 'Toute la famille' : '$nb membre${nb > 1 ? 's' : ''}',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _membres.isEmpty ? null : _choisirDestinataires,
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  SwitchListTile(
                    secondary: Icon(Icons.timer_outlined, color: c.primary),
                    title: const Text('Éphémère'),
                    subtitle: Text(
                      _ephemere
                          ? 'Disparaît dans 24 heures.'
                          : 'Reste dans les archives de la famille.',
                    ),
                    value: _ephemere,
                    onChanged: (v) => setState(() => _ephemere = v),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.md, MBSpace.page, MBSpace.md),
          decoration: const BoxDecoration(
            color: MBColors.surface,
            border: Border(top: BorderSide(color: MBColors.borderLight)),
          ),
          child: FilledButton.icon(
            onPressed: _envoi ? null : _partager,
            icon: _envoi
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.send_rounded),
            label: Text(_envoi ? 'Envoi…' : 'Partager'),
          ),
        ),
      ),
    );
  }

  Widget _apercu(MBThemeColors c) {
    if (widget.mediaType == StoryMediaType.photo) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: Image.file(
          File(widget.mediaUrl),
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(height: 200, color: c.bgMuted),
        ),
      );
    }
    final audio = widget.mediaType == StoryMediaType.audio;
    return Container(
      height: 140,
      color: c.night,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
            child: Icon(
              audio ? Icons.mic_rounded : Icons.videocam_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(height: MBSpace.sm),
          Text(
            audio ? 'Récit audio prêt à partager' : 'Vidéo prête à partager',
            style: MBText.title.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}
