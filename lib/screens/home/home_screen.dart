import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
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

/// Accueil : salutation, carte sombre de la famille (chiffres, avancement de
/// l'arbre, actions principales), entrées illustrées vers les rubriques, puis
/// raccourcis, anniversaires, membres récents et stories.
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
    if (!mounted) return;
    // L'arbre est déjà sur l'appareil : on l'affiche sans attendre le réseau.
    setState(() {
      _prenom = prenom;
      _initiales = '${prenom.isNotEmpty ? prenom[0] : ''}${nom.isNotEmpty ? nom[0] : ''}'
          .toUpperCase();
      _famille = prefs.getString('api_famille_nom') ?? '';
      _canEdit = canEdit;
      _isAdmin = role == 'admin' || role == 'gestionnaire';
      _toutes = toutes;
      _nbUnions = unions;
      _consultation = role == 'viewonly';
      _loading = false;
    });

    final storyService = FamilyStoryService();
    final timeline = TimelineService();
    final notifsFutur = role == 'viewonly' ? null : ApiService.getNotifications();
    await Future.wait([
      if (storyService.stories.isEmpty) storyService.refresh(),
      if (timeline.events.isEmpty) timeline.refresh(),
    ]);
    final notifs = await notifsFutur;
    if (!mounted) return;
    setState(() {
      _nbEvents = timeline.events.length;
      _nonLues = notifs?.nonLues ?? 0;
      _stories = storyService.stories.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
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
        MBSkeleton(height: 58),
        SizedBox(height: 16),
        MBSkeleton(height: 216, radius: MBRadius.xl),
        SizedBox(height: 24),
        MBSkeleton(height: 76),
        SizedBox(height: 10),
        MBSkeleton(height: 76),
        SizedBox(height: 10),
        MBSkeleton(height: 76),
      ];

  List<Widget> _content(HomeActions a) {
    final c = context.mb;
    final gens = PersonneUi.generations(_toutes);
    final anniversaires = PersonneUi.anniversaires(_toutes).take(3).toList();
    final recents = [..._toutes]..sort((x, y) => y.createdAt.compareTo(x.createdAt));

    return [
      // ── Salutation ───────────────────────────────────────────────
      Text(
        _prenom.isEmpty ? 'Bonjour 👋' : 'Bonjour, $_prenom 👋',
        style: MBText.display,
      ),
      const SizedBox(height: 2),
      Text('Quelle histoire ajoute-t-on aujourd\'hui ?',
          style: MBText.body.copyWith(color: MBColors.textSecondary)),
      const SizedBox(height: MBSpace.lg),

      // ── Carte de la famille ──────────────────────────────────────
      _FamilleCard(
        famille: _famille,
        membres: _toutes.length,
        generations: gens,
        unions: _nbUnions,
        completion: PersonneUi.completion(_toutes),
        onOpenTree: a.openTree,
        onAddMember: _canEdit ? a.addMember : null,
        onOpenMembers: a.openMembers,
      ),
      const SizedBox(height: MBSpace.xl),

      // ── Rubriques ────────────────────────────────────────────────
      Text('Votre mémoire familiale', style: MBText.h1),
      Text('Les vivants, les aînés et leurs histoires, à portée de main.',
          style: MBText.bodySmall),
      const SizedBox(height: MBSpace.md),
      _RubriqueCard(
        titre: 'Stories',
        texte: _stories.isEmpty
            ? 'Photos, vidéos et voix des aînés'
            : _compte(_stories.length, 'souvenir partagé', 'souvenirs partagés'),
        image: 'souvenirs',
        fond: const [MBColors.terreSoft, MBColors.terreBg],
        encre: MBColors.terre,
        onTap: a.openStories,
      ),
      const SizedBox(height: 10),
      _RubriqueCard(
        titre: 'Membres',
        texte: _toutes.isEmpty
            ? 'Chercher par nom, lieu ou année'
            : _compte(_toutes.length, 'fiche à parcourir', 'fiches à parcourir'),
        image: 'membres',
        fond: [c.primaryBg, c.bgMuted],
        encre: c.primaryDark,
        onTap: a.openMembers,
      ),
      const SizedBox(height: 10),
      _RubriqueCard(
        titre: 'Événements',
        texte: _nbEvents == 0
            ? 'Naissances, mariages, réussites'
            : _compte(_nbEvents, 'moment dans la frise', 'moments dans la frise'),
        image: 'evenements',
        fond: [c.primaryDark, c.night],
        encre: Colors.white,
        onTap: a.openEvents,
      ),
      const SizedBox(height: 10),
      _RubriqueCard(
        titre: 'Jeux',
        texte: 'Un quiz sur votre propre famille',
        image: 'jeux',
        fond: const [Colors.white, Colors.white],
        encre: c.primaryDark,
        onTap: a.play,
      ),
      const SizedBox(height: MBSpace.xl),

      // ── Actions rapides ──────────────────────────────────────────
      const MBSectionHeader(title: 'Actions rapides'),
      SizedBox(
        // Suit la taille de texte choisie dans le téléphone.
        height: 24 + MediaQuery.textScalerOf(context).scale(42),
        child: ListView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          children: [
            MBQuickAction(
              icon: Icons.mic_rounded,
              title: 'Partager un souvenir',
              subtitle: 'Photo, vidéo ou voix',
              accent: MBColors.terre,
              onTap: a.openStories,
            ),
            if (_canEdit) ...[
              const SizedBox(width: 10),
              MBQuickAction(
                icon: Icons.favorite_rounded,
                title: 'Créer une union',
                subtitle: 'Mariage, couple',
                accent: MBColors.pink,
                onTap: a.addUnion,
              ),
            ],
            if (_isAdmin) ...[
              const SizedBox(width: 10),
              MBQuickAction(
                icon: Icons.qr_code_2_rounded,
                title: 'Inviter la famille',
                subtitle: 'Code et QR code',
                onTap: a.invite,
              ),
            ],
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

String _compte(int n, String un, String plusieurs) => '$n ${n > 1 ? plusieurs : un}';

/// Carte sombre en tête d'accueil : le nom de la famille, ses chiffres,
/// l'avancement de l'arbre et les deux actions principales.
class _FamilleCard extends StatelessWidget {
  final String famille;
  final int membres;
  final int generations;
  final int unions;
  final int completion;
  final VoidCallback onOpenTree;
  /// Null pour un compte en consultation : on propose les fiches à la place.
  final VoidCallback? onAddMember;
  final VoidCallback onOpenMembers;

  const _FamilleCard({
    required this.famille,
    required this.membres,
    required this.generations,
    required this.unions,
    required this.completion,
    required this.onOpenTree,
    required this.onAddMember,
    required this.onOpenMembers,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final vide = membres == 0;
    final doux = Colors.white.withValues(alpha: 0.78);
    final radius = BorderRadius.circular(MBRadius.xl);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.primaryDark, c.night],
        ),
        boxShadow: [
          BoxShadow(
            color: c.night.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned(
              right: -34,
              top: -18,
              child: Opacity(
                opacity: 0.09,
                child: SvgPicture.asset('assets/images/accueil/filigrane.svg',
                    width: 190, height: 190, excludeFromSemantics: true),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    famille.isEmpty ? 'Votre famille' : 'Famille $famille',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MBText.title.copyWith(color: MBColors.terreClaire),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    vide ? 'Votre arbre commence ici' : _compte(membres, 'membre', 'membres'),
                    style: MBText.display.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    vide
                        ? 'Ajoutez une première personne : vous, un parent, un aîné.'
                        : '${_compte(generations, 'génération', 'générations')} · '
                            '${_compte(unions, 'union', 'unions')}',
                    style: MBText.body.copyWith(color: doux),
                  ),
                  if (!vide) ...[
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(MBRadius.full),
                      child: LinearProgressIndicator(
                        value: completion / 100,
                        minHeight: 6,
                        color: MBColors.terreClaire,
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      completion >= 100
                          ? 'Dates et lieux de naissance complets'
                          : 'Dates et lieux de naissance remplis à $completion %',
                      style: MBText.bodySmall.copyWith(color: doux),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _BoutonCarte(
                          icon: Icons.account_tree_rounded,
                          label: 'Ouvrir l\'arbre',
                          plein: true,
                          onTap: onOpenTree,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: onAddMember != null
                            ? _BoutonCarte(
                                icon: Icons.person_add_alt_1_rounded,
                                label: 'Ajouter',
                                onTap: onAddMember!,
                              )
                            : _BoutonCarte(
                                icon: Icons.groups_rounded,
                                label: 'Membres',
                                onTap: onOpenMembers,
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BoutonCarte extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool plein;
  final VoidCallback onTap;
  const _BoutonCarte({
    required this.icon,
    required this.label,
    required this.onTap,
    this.plein = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: plein ? Colors.white : Colors.white.withValues(alpha: 0.08),
        foregroundColor: plein ? c.primaryDark : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        side: plein ? null : BorderSide(color: Colors.white.withValues(alpha: 0.45)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MBRadius.lg)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            Icon(icon, size: 19),
            const SizedBox(width: 8),
            Text(label),
          ],
        ),
      ),
    );
  }
}

/// Entrée large et illustrée vers une rubrique de l'app.
class _RubriqueCard extends StatelessWidget {
  final String titre;
  final String texte;
  final String image;
  final List<Color> fond;
  final Color encre;
  final VoidCallback onTap;

  const _RubriqueCard({
    required this.titre,
    required this.texte,
    required this.image,
    required this.fond,
    required this.encre,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sombre = encre == Colors.white;
    final radius = BorderRadius.circular(MBRadius.card);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(colors: fond),
        boxShadow: MBShadow.sm,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                // Halo derrière l'illustration, coupé par le bord de la carte.
                Positioned(
                  right: 22,
                  top: -14,
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: sombre
                          ? Colors.white.withValues(alpha: 0.10)
                          : encre.withValues(alpha: 0.07),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(titre, style: MBText.h3.copyWith(color: encre)),
                            Text(
                              texte,
                              style: MBText.bodySmall.copyWith(
                                color: sombre
                                    ? Colors.white.withValues(alpha: 0.8)
                                    : const Color(0xFF4B5563),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SvgPicture.asset('assets/images/accueil/$image.svg',
                          width: 70, height: 58, excludeFromSemantics: true),
                      const SizedBox(width: 10),
                      Icon(Icons.chevron_right_rounded,
                          color: sombre ? MBColors.terreClaire : encre),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
