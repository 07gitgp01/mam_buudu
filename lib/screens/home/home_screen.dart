import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/personne_repository.dart';
import '../../database/union_repository.dart';
import '../../models/family_story.dart';
import '../../models/personne.dart';
import '../../services/api_service.dart';
import '../../services/family_story_service.dart';
import '../../services/timeline_service.dart';
import '../../theme/mb_theme.dart';
import '../../utils/personne_ui.dart';
import '../../widgets/mb/mb_components.dart';

/// Destinations que l'accueil peut ouvrir ; la navigation principale
/// les fournit pour changer d'onglet sans dupliquer les routes.
class HomeActions {
  final VoidCallback openTree;
  final VoidCallback openStories;
  final VoidCallback openEvents;
  final VoidCallback openMore;
  final VoidCallback openMembers;
  final VoidCallback addMember;
  final VoidCallback addUnion;
  final VoidCallback invite;
  final VoidCallback play;
  final VoidCallback openNotifications;
  final void Function(String personneId) openPerson;

  const HomeActions({
    required this.openTree,
    required this.openStories,
    required this.openEvents,
    required this.openMore,
    required this.openMembers,
    required this.addMember,
    required this.addUnion,
    required this.invite,
    required this.play,
    required this.openNotifications,
    required this.openPerson,
  });
}

/// Accueil (maquette « Home / Dashboard ») : salutation, chiffres clés,
/// aperçu de l'arbre, raccourcis, anniversaires, membres récents, stories.
class HomeScreen extends StatefulWidget {
  final HomeActions actions;
  /// Incrémenté par la navigation après un rafraîchissement des données.
  final int refreshToken;
  final Future<void> Function() onRefresh;

  const HomeScreen({
    super.key,
    required this.actions,
    required this.onRefresh,
    this.refreshToken = 0,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _personnes = PersonneRepository();
  final _unions = UnionRepository();

  bool _loading = true;
  List<Personne> _toutes = [];
  int _nbUnions = 0;
  int _nbEvents = 0;
  List<FamilyStory> _stories = [];
  String _prenom = '';
  String _initiales = '?';
  String _famille = '';
  bool _canEdit = false;
  bool _isAdmin = false;
  int _nonLues = 0;
  bool _consultation = true; // session « lecture seule » : pas de notifications

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant HomeScreen old) {
    super.didUpdateWidget(old);
    if (old.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final prenom = prefs.getString('api_user_prenom') ?? '';
    final nom = prefs.getString('api_user_nom') ?? '';
    final role = prefs.getString('api_user_role') ?? '';
    final canEdit = await ApiService.userCanEdit();
    final toutes = await _personnes.getAll();
    final unions = await _unions.getCount();
    final storyService = FamilyStoryService();
    if (storyService.stories.isEmpty) await storyService.refresh();
    final timeline = TimelineService();
    if (timeline.events.isEmpty) await timeline.refresh();
    final notifs = role == 'viewonly' ? null : await ApiService.getNotifications();
    if (!mounted) return;
    setState(() {
      _prenom = prenom;
      _initiales = '${prenom.isNotEmpty ? prenom[0] : ''}${nom.isNotEmpty ? nom[0] : ''}'
          .toUpperCase();
      _famille = prefs.getString('api_famille_nom') ?? '';
      _canEdit = canEdit;
      _isAdmin = role == 'admin' || role == 'gestionnaire';
      _toutes = toutes;
      _nbUnions = unions;
      _nbEvents = timeline.events.length;
      _nonLues = notifs?.nonLues ?? 0;
      _consultation = role == 'viewonly';
      _stories = storyService.stories.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _loading = false;
    });
  }

  Future<void> _pullToRefresh() async {
    await widget.onRefresh();
    await Future.wait([FamilyStoryService().refresh(), TimelineService().refresh()]);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.actions;
    return Scaffold(
      appBar: MBTopBar(
        section: 'Accueil',
        userInitials: _initiales.isEmpty ? '?' : _initiales,
        onAvatarTap: a.openMore,
        onBellTap: _consultation ? null : a.openNotifications,
        hasUnread: _nonLues > 0,
      ),
      body: RefreshIndicator(
        onRefresh: _pullToRefresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, 8, MBSpace.page, 32),
          children: _loading ? _skeleton() : _content(a),
        ),
      ),
    );
  }

  List<Widget> _skeleton() => const [
        MBSkeleton(height: 70),
        SizedBox(height: 16),
        Row(children: [
          Expanded(child: MBSkeleton(height: 104)),
          SizedBox(width: 10),
          Expanded(child: MBSkeleton(height: 104)),
          SizedBox(width: 10),
          Expanded(child: MBSkeleton(height: 104)),
        ]),
        SizedBox(height: 16),
        MBSkeleton(height: 260, radius: MBRadius.hero),
        SizedBox(height: 16),
        MBSkeleton(height: 120),
      ];

  List<Widget> _content(HomeActions a) {
    final c = context.mb;
    final gens = PersonneUi.generations(_toutes);
    final anniversaires = PersonneUi.anniversaires(_toutes).take(3).toList();
    final recents = [..._toutes]..sort((x, y) => y.createdAt.compareTo(x.createdAt));

    return [
      // ── Salutation ───────────────────────────────────────────────
      if (_famille.isNotEmpty) ...[
        Align(
          alignment: Alignment.centerLeft,
          child: MBPill(
            label: 'Famille $_famille',
            icon: Icons.park_rounded,
            color: MBColors.terre,
            background: MBColors.terreBg,
          ),
        ),
        const SizedBox(height: 8),
      ],
      Text(
        _prenom.isEmpty ? 'Bonjour 👋' : 'Bonjour, $_prenom 👋',
        style: MBText.display,
      ),
      const SizedBox(height: 4),
      Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${_toutes.length} membre${_toutes.length > 1 ? 's' : ''} · '
              '$gens génération${gens > 1 ? 's' : ''} · $_nbUnions union${_nbUnions > 1 ? 's' : ''}',
              style: MBText.bodySmall,
            ),
          ),
        ],
      ),
      const SizedBox(height: MBSpace.lg),

      // ── Chiffres clés ────────────────────────────────────────────
      Row(
        children: [
          Expanded(
            child: MBStatTile(
              icon: Icons.groups_rounded,
              value: '${_toutes.length}',
              label: 'Membres',
              background: c.primaryBg,
              onTap: a.openMembers,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: MBStatTile(
              icon: Icons.auto_stories_rounded,
              value: '${_stories.length}',
              label: 'Stories',
              accent: MBColors.terre,
              background: MBColors.terreSoft,
              onTap: a.openStories,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: MBStatTile(
              icon: Icons.event_rounded,
              value: '$_nbEvents',
              label: 'Événements',
              accent: c.primaryDark,
              background: c.primaryBg,
              onTap: a.openEvents,
            ),
          ),
        ],
      ),
      const SizedBox(height: MBSpace.lg),

      // ── Aperçu de l'arbre ────────────────────────────────────────
      _TreePreviewCard(personnes: _toutes, onOpen: a.openTree),
      const SizedBox(height: MBSpace.xl),

      // ── Actions rapides ──────────────────────────────────────────
      MBSectionHeader(
        title: 'Actions rapides',
        trailing: Text(_canEdit ? '5 raccourcis' : '3 raccourcis', style: MBText.bodySmall),
      ),
      SizedBox(
        height: 66,
        child: ListView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          children: [
            if (_canEdit) ...[
              MBQuickAction(
                icon: Icons.person_add_alt_1_rounded,
                title: 'Ajouter un membre',
                subtitle: 'Naissance, aîné…',
                onTap: a.addMember,
              ),
              const SizedBox(width: 10),
            ],
            MBQuickAction(
              icon: Icons.mic_rounded,
              title: 'Partager un souvenir',
              subtitle: 'Photo, vidéo ou voix',
              accent: MBColors.terre,
              onTap: a.openStories,
            ),
            const SizedBox(width: 10),
            if (_canEdit) ...[
              MBQuickAction(
                icon: Icons.favorite_rounded,
                title: 'Créer une union',
                subtitle: 'Mariage, couple',
                accent: MBColors.pink,
                onTap: a.addUnion,
              ),
              const SizedBox(width: 10),
            ],
            if (_isAdmin) ...[
              MBQuickAction(
                icon: Icons.qr_code_2_rounded,
                title: 'Inviter la famille',
                subtitle: 'Code et QR code',
                onTap: a.invite,
              ),
              const SizedBox(width: 10),
            ],
            MBQuickAction(
              icon: Icons.sports_esports_rounded,
              title: 'Jouer',
              subtitle: 'Quiz familiaux',
              accent: MBColors.warning,
              onTap: a.play,
            ),
          ],
        ),
      ),
      const SizedBox(height: MBSpace.xl),

      // ── Anniversaires à venir ────────────────────────────────────
      MBSectionHeader(
        title: 'Anniversaires à venir',
        icon: Icons.celebration_rounded,
        actionLabel: 'Calendrier',
        onAction: a.openEvents,
      ),
      if (anniversaires.isEmpty)
        MBCard(
          child: Row(
            children: [
              Icon(Icons.cake_outlined, color: c.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Aucun anniversaire dans les 60 prochains jours. '
                  'Ajoutez les dates de naissance complètes pour en être averti.',
                  style: MBText.bodySmall,
                ),
              ),
            ],
          ),
        )
      else
        MBCard(
          padding: const EdgeInsets.symmetric(horizontal: MBSpace.lg, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < anniversaires.length; i++) ...[
                if (i > 0) const Divider(),
                _BirthdayRow(
                  a: anniversaires[i],
                  onTap: () => a.openPerson(anniversaires[i].personne.id),
                ),
              ],
            ],
          ),
        ),
      const SizedBox(height: MBSpace.xl),

      // ── Membres récents ──────────────────────────────────────────
      MBSectionHeader(
        title: 'Membres récents',
        actionLabel: 'Voir tout',
        onAction: a.openMembers,
      ),
      if (recents.isEmpty)
        MBCard(
          child: MBEmptyState(
            icon: Icons.group_add_rounded,
            title: 'Votre arbre est vide',
            message: 'Commencez par ajouter les membres de votre famille.',
            actionLabel: _canEdit ? 'Ajouter un membre' : null,
            onAction: a.addMember,
          ),
        )
      else
        SizedBox(
          height: 172,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: recents.length.clamp(0, 10),
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) => _MemberCard(
              p: recents[i],
              onTap: () => a.openPerson(recents[i].id),
            ),
          ),
        ),
      const SizedBox(height: MBSpace.xl),

      // ── Chroniques familiales (stories) ─────────────────────────
      MBSectionHeader(
        title: 'Chroniques familiales',
        icon: Icons.rss_feed_rounded,
        actionLabel: 'Tout voir',
        onAction: a.openStories,
      ),
      if (_stories.isEmpty)
        MBCard(
          child: MBEmptyState(
            icon: Icons.auto_stories_rounded,
            title: 'Aucune story pour le moment',
            message: 'Partagez une photo, une vidéo ou un récit pour la famille.',
            actionLabel: 'Partager un souvenir',
            onAction: a.openStories,
          ),
        )
      else
        for (final s in _stories.take(3)) ...[
          _StoryCard(story: s, onTap: a.openStories),
          const SizedBox(height: 12),
        ],
    ];
  }
}

/// Carte « Explorez votre arbre » avec un mini-arbre (3 aînés reliés).
class _TreePreviewCard extends StatelessWidget {
  final List<Personne> personnes;
  final VoidCallback onOpen;
  const _TreePreviewCard({required this.personnes, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final aines = personnes.where((p) => p.dateNaissance != null).toList()
      ..sort((a, b) => a.dateNaissance!.annee.compareTo(b.dateNaissance!.annee));
    final noeuds = (aines.isNotEmpty ? aines : personnes).take(3).toList();
    final completion = PersonneUi.completion(personnes);

    return MBCard(
      padding: const EdgeInsets.all(20),
      radius: BorderRadius.circular(MBRadius.hero),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('ARBRE FAMILIAL',
                    style: MBText.overline.copyWith(color: c.primary)),
              ),
              Icon(Icons.park_rounded, color: c.primary),
            ],
          ),
          const SizedBox(height: 4),
          Text('Explorez votre arbre', style: MBText.h1),
          const SizedBox(height: 4),
          Text(
            personnes.isEmpty
                ? 'Ajoutez vos premiers membres pour faire pousser l\'arbre.'
                : 'Arbre complété à $completion %. Enrichissez les fiches '
                    '(dates, lieux) pour le compléter.',
            style: MBText.bodySmall.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 16),
          Container(
            height: 150,
            decoration: BoxDecoration(
              color: c.primaryBg,
              borderRadius: BorderRadius.circular(MBRadius.xl),
            ),
            child: noeuds.isEmpty
                ? Center(child: Icon(Icons.account_tree_rounded, size: 48, color: c.primaryLight))
                : CustomPaint(
                    painter: _MiniTreePainter(c.primaryLight, noeuds.length),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (var i = 0; i < noeuds.length; i++)
                          _MiniNode(p: noeuds[i], highlight: i == noeuds.length ~/ 2),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onOpen,
              style: FilledButton.styleFrom(backgroundColor: c.primaryDark),
              icon: const Icon(Icons.account_tree_rounded, size: 20),
              label: const Text("Ouvrir l'arbre complet"),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniNode extends StatelessWidget {
  final Personne p;
  final bool highlight;
  const _MiniNode({required this.p, required this.highlight});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        MBAvatar(
          initials: PersonneUi.initiales(p),
          photo: PersonneUi.photo(p),
          size: highlight ? 56 : 46,
          ring: true,
          ringColor: highlight ? c.primary : Colors.white,
        ),
        const SizedBox(height: 6),
        Text(PersonneUi.prenom(p),
            style: MBText.label.copyWith(color: highlight ? c.primaryDark : MBColors.textPrimary)),
        Text(p.dateNaissance != null ? '${p.dateNaissance!.annee}' : '—',
            style: MBText.bodySmall.copyWith(fontSize: 10)),
      ],
    );
  }
}

class _MiniTreePainter extends CustomPainter {
  final Color color;
  final int count;
  _MiniTreePainter(this.color, this.count);

  @override
  void paint(Canvas canvas, Size size) {
    if (count < 2) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final y = size.height * 0.36;
    final step = size.width / (count + 1);
    canvas.drawLine(Offset(step, y), Offset(step * count, y), paint);
    final dot = Paint()..color = color;
    for (var i = 1; i <= count; i++) {
      canvas.drawCircle(Offset(step * i, y), 3, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniTreePainter old) => old.color != color || old.count != count;
}

class _BirthdayRow extends StatelessWidget {
  final Anniversaire a;
  final VoidCallback onTap;
  const _BirthdayRow({required this.a, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final mois = DateFormat.MMM('fr_FR').format(a.date).replaceAll('.', '').toUpperCase();
    final proche = a.jours <= 7;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 56,
              decoration: BoxDecoration(
                color: proche ? MBColors.terreBg : c.bgMuted,
                borderRadius: BorderRadius.circular(MBRadius.lg),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(mois,
                      style: MBText.overline.copyWith(
                          fontSize: 10, color: proche ? MBColors.terre : c.primaryDark)),
                  Text('${a.date.day}',
                      style: MBText.h1.copyWith(
                          height: 1.1, color: proche ? MBColors.terre : c.primaryDark)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Anniversaire · ${a.age} ans', style: MBText.title),
                  Text(a.personne.nomComplet, style: MBText.bodySmall),
                ],
              ),
            ),
            MBPill(
              label: a.quand,
              dense: true,
              color: proche ? MBColors.terre : c.primaryDark,
              background: proche ? MBColors.terreSoft : c.bgMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  final Personne p;
  final VoidCallback onTap;
  const _MemberCard({required this.p, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final vivant = PersonneUi.estVivant(p);
    return SizedBox(
      width: 140,
      child: MBCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                MBAvatar(
                  initials: PersonneUi.initiales(p),
                  photo: PersonneUi.photo(p),
                  size: 60,
                  ring: true,
                  ringColor: vivant ? c.primaryLight : MBColors.border,
                ),
                Positioned(
                  right: 2,
                  bottom: 2,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: vivant ? c.primary : MBColors.textMuted,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(PersonneUi.prenom(p),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: MBText.title),
            Text(PersonneUi.nom(p),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: MBText.bodySmall),
            const Spacer(),
            Text(
              PersonneUi.dates(p) ?? 'Naissance inconnue',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MBText.bodySmall.copyWith(fontSize: 11, color: c.primaryDark),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoryCard extends StatelessWidget {
  final FamilyStory story;
  final VoidCallback onTap;
  const _StoryCard({required this.story, required this.onTap});

  String _ago(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes.clamp(1, 59)} min';
    if (diff.inHours < 24) return 'il y a ${diff.inHours} h';
    if (diff.inDays == 1) return 'hier';
    if (diff.inDays < 7) return 'il y a ${diff.inDays} jours';
    return DateFormat('d MMM', 'fr_FR').format(d);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final name = story.creatorName.trim().isEmpty ? 'Un membre' : story.creatorName.trim();
    final parts = name.split(RegExp(r'\s+'));
    final ini = parts.take(2).map((s) => s.isEmpty ? '' : s[0]).join().toUpperCase();
    final isImage = story.mediaType == StoryMediaType.photo && story.mediaUrl.startsWith('http');
    final isAudio = story.mediaType == StoryMediaType.audio;
    final isVideo = story.mediaType == StoryMediaType.video;

    return MBCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MBAvatar(initials: ini, photo: story.creatorAvatar, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: MBText.title),
                    Text(_ago(story.createdAt), style: MBText.bodySmall.copyWith(fontSize: 11)),
                  ],
                ),
              ),
              if (story.tag != null && story.tag!.isNotEmpty)
                MBPill(
                  label: story.tag!.toUpperCase(),
                  dense: true,
                  color: MBColors.terre,
                  background: MBColors.terreSoft,
                ),
            ],
          ),
          if (story.caption.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(story.caption, maxLines: 4, overflow: TextOverflow.ellipsis, style: MBText.body),
          ],
          if (isImage) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(MBRadius.xl),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: MBAvatarImage(url: story.mediaUrl),
              ),
            ),
          ] else if (isAudio || isVideo) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: c.night,
                borderRadius: BorderRadius.circular(MBRadius.xl),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: c.primary,
                    child: const Icon(Icons.play_arrow_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(isAudio ? 'Récit audio' : 'Vidéo',
                        style: MBText.title.copyWith(color: Colors.white)),
                  ),
                  Icon(isAudio ? Icons.graphic_eq_rounded : Icons.videocam_rounded,
                      color: c.primaryLight),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.favorite_border_rounded, size: 18, color: MBColors.textSecondary),
              const SizedBox(width: 4),
              Text('${story.apiReactionsCount ?? story.reactions.length}', style: MBText.bodySmall),
              const SizedBox(width: 14),
              Icon(Icons.chat_bubble_outline_rounded, size: 17, color: MBColors.textSecondary),
              const SizedBox(width: 4),
              Text('${story.apiCommentsCount ?? story.comments.length}', style: MBText.bodySmall),
              const Spacer(),
              Text('Voir', style: MBText.label.copyWith(color: c.primary)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Image réseau plein cadre avec repli neutre.
class MBAvatarImage extends StatelessWidget {
  final String url;
  const MBAvatarImage({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        color: context.mb.bgMuted,
        child: Icon(Icons.image_not_supported_outlined, color: context.mb.primary),
      ),
    );
  }
}
