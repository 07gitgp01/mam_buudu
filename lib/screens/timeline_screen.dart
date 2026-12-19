import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/family_connect_theme.dart';
import '../models/timeline_event.dart';
import '../services/timeline_service.dart';
import '../theme/mb_theme.dart';
import '../widgets/mb/mb_components.dart';
import '../widgets/mb/choix_personne.dart';
import '../widgets/date_partielle_picker.dart';
import '../models/date_partielle.dart';
import '../database/personne_repository.dart';
import 'package:intl/intl.dart';

/// Les catégories proposées en filtre (maquette : puces horizontales).
enum _Categorie { tous, naissances, unions, deces, rencontres, autres }

enum _Periode { tout, aVenir, cetteAnnee, passe }

/// Événements de la famille (maquette « Milestone Events ») : frise
/// verticale, filtres par catégorie et par période, création d'événement.
/// Les naissances, unions et décès de l'arbre y apparaissent seuls.
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  final TimelineService _timelineService = TimelineService();
  StreamSubscription<List<TimelineEvent>>? _sub;
  List<TimelineEvent> _events = [];
  bool _isLoading = true;
  _Categorie _categorie = _Categorie.tous;
  _Periode _periode = _Periode.tout;

  @override
  void initState() {
    super.initState();
    // Écouter avant l'initialisation : le stream est broadcast, un
    // événement émis avant l'abonnement serait perdu.
    _sub = _timelineService.eventsStream.listen((events) {
      if (mounted) setState(() => _events = events);
    });
    _charger();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _charger() async {
    try {
      await _timelineService.initialize();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Impossible de charger les événements : $e')));
      }
    }
    if (mounted) {
      setState(() {
        _events = _timelineService.events;
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshTimeline() async {
    await _timelineService.refresh();
    if (mounted) setState(() => _events = _timelineService.events);
  }

  static _Categorie _categorieDe(TimelineEvent e) => switch (e.type) {
    TimelineEventType.birth => _Categorie.naissances,
    TimelineEventType.marriage || TimelineEventType.anniversary => _Categorie.unions,
    TimelineEventType.death => _Categorie.deces,
    TimelineEventType.familyGathering => _Categorie.rencontres,
    _ => _Categorie.autres,
  };

  static String _libelleCategorie(_Categorie c) => switch (c) {
    _Categorie.tous => 'Tous',
    _Categorie.naissances => 'Naissances',
    _Categorie.unions => 'Unions',
    _Categorie.deces => 'Mémoire',
    _Categorie.rencontres => 'Rencontres',
    _Categorie.autres => 'Autres',
  };

  static IconData _iconeCategorie(_Categorie c) => switch (c) {
    _Categorie.tous => Icons.auto_awesome_rounded,
    _Categorie.naissances => Icons.child_friendly_outlined,
    _Categorie.unions => Icons.favorite_border_rounded,
    _Categorie.deces => Icons.local_florist_outlined,
    _Categorie.rencontres => Icons.groups_outlined,
    _Categorie.autres => Icons.celebration_outlined,
  };

  List<TimelineEvent> get _filtres {
    final now = DateTime.now();
    final debutJour = DateTime(now.year, now.month, now.day);
    final liste = _events.where((e) {
      if (_categorie != _Categorie.tous && _categorieDe(e) != _categorie) return false;
      return switch (_periode) {
        _Periode.tout => true,
        _Periode.aVenir => !e.eventDate.isBefore(debutJour),
        _Periode.cetteAnnee => e.eventDate.year == now.year,
        _Periode.passe => e.eventDate.isBefore(debutJour),
      };
    }).toList();
    // À venir : du plus proche au plus lointain ; sinon le plus récent d'abord.
    liste.sort(
      (a, b) => _periode == _Periode.aVenir
          ? a.eventDate.compareTo(b.eventDate)
          : b.eventDate.compareTo(a.eventDate),
    );
    return liste;
  }

  void _createEvent() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateEventScreen()),
    ).then((_) => _refreshTimeline());
  }

  void _viewEventDetails(TimelineEvent event) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => EventDetailsScreen(event: event)));
  }

  void _addReaction(String eventId) async {
    final success = await _timelineService.addReaction(eventId, '❤️');
    if (success) HapticFeedback.lightImpact();
  }

  void _showComments(TimelineEvent event) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => EventCommentsScreen(event: event)));
  }

  void _editEvent(TimelineEvent event) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CreateEventScreen(event: event)),
    ).then((_) => _refreshTimeline());
  }

  void _deleteEvent(TimelineEvent event) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer l\'événement ?'),
        content: Text('« ${event.title} » sera supprimé pour toute la famille.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final messenger = ScaffoldMessenger.of(context);
              final success = await _timelineService.deleteEvent(event.id);
              if (success) {
                messenger.showSnackBar(const SnackBar(content: Text('Événement supprimé')));
              }
            },
            style: TextButton.styleFrom(foregroundColor: MBColors.error),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final filtres = _filtres;
    final aVenir = _events.where((e) => !e.eventDate.isBefore(DateTime.now())).length;

    return Scaffold(
      appBar: const MBTopBar(section: 'Événements'),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refreshTimeline,
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(MBSpace.page, 4, MBSpace.page, 0),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.spa_outlined, size: 16, color: c.primary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'LA VIE DE LA FAMILLE',
                                  style: MBText.overline.copyWith(color: c.primary),
                                ),
                              ),
                              if (aVenir > 0)
                                MBPill(
                                  label: '$aVenir à venir',
                                  dense: true,
                                  color: MBColors.terre,
                                  background: MBColors.terreBg,
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(child: Text('Événements', style: MBText.display)),
                              FilledButton.icon(
                                onPressed: _createEvent,
                                icon: const Icon(Icons.add_rounded),
                                label: const Text('Ajouter'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Naissances, unions, souvenirs et rencontres de la famille, '
                            'au fil du temps.',
                            style: MBText.bodySmall.copyWith(fontSize: 13),
                          ),
                          const SizedBox(height: 14),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(child: _puces()),
                  if (filtres.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: MBEmptyState(
                          icon: Icons.event_note_rounded,
                          title: _events.isEmpty
                              ? 'Aucun événement pour le moment'
                              : 'Aucun événement pour ce filtre',
                          message: _events.isEmpty
                              ? 'Les naissances et unions de l\'arbre apparaîtront ici. '
                                    'Ajoutez aussi vos rencontres et célébrations.'
                              : 'Essayez une autre catégorie ou une autre période.',
                          actionLabel: 'Ajouter un événement',
                          onAction: _createEvent,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(MBSpace.page, 8, MBSpace.page, 32),
                      sliver: SliverList.builder(
                        itemCount: filtres.length,
                        itemBuilder: (_, i) {
                          final e = filtres[i];
                          final annee = e.eventDate.year;
                          final nouvelleAnnee = i == 0 || filtres[i - 1].eventDate.year != annee;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (nouvelleAnnee)
                                Padding(
                                  padding: EdgeInsets.only(top: i == 0 ? 4 : 8, bottom: 10),
                                  child: Row(
                                    children: [
                                      MBPill(
                                        label: '$annee',
                                        color: Colors.white,
                                        background: c.primaryDark,
                                      ),
                                      const SizedBox(width: 8),
                                      const Expanded(child: Divider()),
                                    ],
                                  ),
                                ),
                              _EvenementFrise(
                                event: e,
                                dernier: i == filtres.length - 1,
                                categorie: _libelleCategorie(_categorieDe(e)),
                                icone: _iconeCategorie(_categorieDe(e)),
                                onTap: () => _viewEventDetails(e),
                                onReact: () => _addReaction(e.id),
                                onComment: () => _showComments(e),
                                onEdit: e.isAuto ? null : () => _editEvent(e),
                                onDelete: e.isAuto ? null : () => _deleteEvent(e),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _puces() {
    final c = context.mb;
    int nb(_Categorie cat) => cat == _Categorie.tous
        ? _events.length
        : _events.where((e) => _categorieDe(e) == cat).length;

    Widget puce(String label, bool actif, VoidCallback onTap, {IconData? icon, bool plein = true}) {
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: actif ? (plein ? c.primaryDark : c.bgMuted) : Colors.white,
          shape: StadiumBorder(
            side: BorderSide(color: actif ? Colors.transparent : MBColors.border),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: actif && plein ? Colors.white : c.primaryDark),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: MBText.label.copyWith(
                      color: actif ? (plein ? Colors.white : c.primaryDark) : MBColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: MBSpace.page),
            children: [
              for (final cat in _Categorie.values)
                if (cat == _Categorie.tous || nb(cat) > 0)
                  puce(
                    '${_libelleCategorie(cat)} (${nb(cat)})',
                    _categorie == cat,
                    () => setState(() => _categorie = cat),
                    icon: _iconeCategorie(cat),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: MBSpace.page),
            children: [
              for (final (p, l) in [
                (_Periode.tout, 'Toutes les dates'),
                (_Periode.aVenir, 'À venir'),
                (_Periode.cetteAnnee, '${DateTime.now().year}'),
                (_Periode.passe, 'Passés'),
              ])
                puce(l, _periode == p, () => setState(() => _periode = p), plein: false),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Un événement sur la frise : pastille colorée + rail à gauche, carte à droite.
class _EvenementFrise extends StatelessWidget {
  final TimelineEvent event;
  final bool dernier;
  final String categorie;
  final IconData icone;
  final VoidCallback onTap;
  final VoidCallback onReact;
  final VoidCallback onComment;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _EvenementFrise({
    required this.event,
    required this.dernier,
    required this.categorie,
    required this.icone,
    required this.onTap,
    required this.onReact,
    required this.onComment,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final memoire = event.type == TimelineEventType.death;
    final couleur = switch (event.type) {
      TimelineEventType.birth => c.primary,
      TimelineEventType.marriage || TimelineEventType.anniversary => MBColors.pink,
      TimelineEventType.death => MBColors.textSecondary,
      _ => MBColors.terre,
    };
    final today = DateTime.now();
    final jours = DateTime(
      event.eventDate.year,
      event.eventDate.month,
      event.eventDate.day,
    ).difference(DateTime(today.year, today.month, today.day)).inDays;
    final quand = event.metadata['precision'] == 'annee'
        ? null
        : jours == 0
        ? "Aujourd'hui"
        : jours == 1
        ? 'Demain'
        : jours > 1 && jours <= 60
        ? 'Dans $jours jours'
        : null;
    final image =
        event.thumbnailUrl ?? event.mediaUrls.where((u) => u.startsWith('http')).firstOrNull;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                const SizedBox(height: 14),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(color: couleur, shape: BoxShape.circle),
                  child: Icon(icone, size: 16, color: Colors.white),
                ),
                if (!dernier)
                  Expanded(
                    child: Container(width: 2, color: c.primaryLight.withValues(alpha: 0.6)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: MBCard(
                onTap: onTap,
                color: memoire ? MBColors.bgNeutral : Colors.white,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        MBPill(
                          label: categorie,
                          dense: true,
                          color: couleur,
                          background: couleur.withValues(alpha: 0.12),
                        ),
                        if (quand != null) ...[
                          const SizedBox(width: 6),
                          MBPill(label: quand, dense: true, icon: Icons.schedule_rounded),
                        ],
                        const Spacer(),
                        Text(
                          DateFormat(switch (event.metadata['precision']) {
                            'annee' => 'yyyy',
                            'mois' => 'MMMM yyyy',
                            _ => 'd MMM yyyy',
                          }, 'fr_FR').format(event.eventDate),
                          style: MBText.label.copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(event.title, style: MBText.h3.copyWith(fontSize: 17)),
                    if (event.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        event.description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: MBText.bodySmall,
                      ),
                    ],
                    if (image != null) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(MBRadius.xl),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: Image.network(
                            image,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(color: c.bgMuted),
                          ),
                        ),
                      ),
                    ],
                    if ((event.location ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.place_outlined, size: 15, color: c.primary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              event.location!,
                              style: MBText.bodySmall.copyWith(color: MBColors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _Mini(
                          icon: event.reactions.isEmpty
                              ? Icons.favorite_border_rounded
                              : Icons.favorite_rounded,
                          label: '${event.reactions.length}',
                          couleur: event.reactions.isEmpty ? null : MBColors.pink,
                          onTap: onReact,
                        ),
                        const SizedBox(width: 6),
                        _Mini(
                          icon: Icons.chat_bubble_outline_rounded,
                          label: '${event.comments.length}',
                          onTap: onComment,
                        ),
                        const Spacer(),
                        if (event.isAuto)
                          MBPill(
                            label: 'Depuis l\'arbre',
                            icon: Icons.account_tree_outlined,
                            dense: true,
                            color: MBColors.textSecondary,
                            background: MBColors.bgNeutral,
                          )
                        else if (onEdit != null || onDelete != null)
                          PopupMenuButton<String>(
                            icon: const Icon(
                              Icons.more_horiz_rounded,
                              color: MBColors.textSecondary,
                            ),
                            onSelected: (v) => v == 'edit' ? onEdit?.call() : onDelete?.call(),
                            itemBuilder: (_) => [
                              if (onEdit != null)
                                const PopupMenuItem(value: 'edit', child: Text('Modifier')),
                              if (onDelete != null)
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Supprimer', style: TextStyle(color: MBColors.error)),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? couleur;
  final VoidCallback onTap;
  const _Mini({required this.icon, required this.label, required this.onTap, this.couleur});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.mb.primaryBg,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              Icon(icon, size: 16, color: couleur ?? MBColors.textSecondary),
              const SizedBox(width: 4),
              Text(label, style: MBText.label.copyWith(fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Création ou modification d'un événement de la famille.
///
/// Seuls les champs que l'API garde sont proposés : titre, type, date
/// (année seule, année et mois, ou date complète), personne concernée
/// et description.
class CreateEventScreen extends StatefulWidget {
  final TimelineEvent? event; // Pour l'édition

  const CreateEventScreen({super.key, this.event});

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _TypeEvenement {
  final TimelineEventType type;
  final String libelle;
  final IconData icone;
  const _TypeEvenement(this.type, this.libelle, this.icone);
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titreCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _personneCtrl = TextEditingController();

  TimelineEventType _type = TimelineEventType.custom;
  DatePartielle? _date;
  bool _enregistrement = false;

  // Les six types que l'API connaît.
  static const _types = [
    _TypeEvenement(TimelineEventType.birth, 'Naissance', Icons.child_friendly_outlined),
    _TypeEvenement(TimelineEventType.marriage, 'Mariage', Icons.favorite_border_rounded),
    _TypeEvenement(TimelineEventType.death, 'Décès', Icons.local_florist_outlined),
    _TypeEvenement(TimelineEventType.achievement, 'Réussite', Icons.emoji_events_outlined),
    _TypeEvenement(TimelineEventType.travel, 'Voyage', Icons.flight_takeoff_rounded),
    _TypeEvenement(TimelineEventType.custom, 'Autre', Icons.auto_awesome_outlined),
  ];

  bool get _edition => widget.event != null;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    if (e != null) {
      _titreCtrl.text = e.title;
      _descriptionCtrl.text = e.description;
      _personneCtrl.text = e.location ?? '';
      _type = _types.any((t) => t.type == e.type) ? e.type : _typeProche(e.type);
      final precision = e.metadata['precision'];
      _date = DatePartielle(
        annee: e.eventDate.year,
        mois: precision == 'annee' ? null : e.eventDate.month,
        jour: precision == 'jour' || precision == null ? e.eventDate.day : null,
      );
    } else {
      final now = DateTime.now();
      _date = DatePartielle(annee: now.year, mois: now.month, jour: now.day);
    }
  }

  // Types mobiles hérités, ramenés à ceux de l'API.
  TimelineEventType _typeProche(TimelineEventType t) => switch (t) {
    TimelineEventType.graduation || TimelineEventType.career => TimelineEventType.achievement,
    _ => TimelineEventType.custom,
  };

  @override
  void dispose() {
    _titreCtrl.dispose();
    _descriptionCtrl.dispose();
    _personneCtrl.dispose();
    super.dispose();
  }

  Future<void> _choisirDansArbre() async {
    final personnes = await PersonneRepository().getAll();
    if (!mounted) return;
    final p = await choisirPersonne(context, personnes: personnes, titre: 'Qui est concerné ?');
    if (p != null) setState(() => _personneCtrl.text = p.nomComplet);
  }

  Future<void> _enregistrer() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final date = _date;
    if (date == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Indiquez au moins l\'année de l\'événement.')));
      return;
    }
    setState(() => _enregistrement = true);
    final service = TimelineService();
    final eventDate = DateTime(date.annee, date.mois ?? 1, date.jour ?? 1);
    final personne = _personneCtrl.text.trim();
    bool ok;
    if (_edition) {
      ok = await service.updateEvent(
        widget.event!.id,
        title: _titreCtrl.text.trim(),
        description: _descriptionCtrl.text.trim(),
        type: _type,
        eventDate: eventDate,
        apiDate: date.toStorage(),
        location: personne,
      );
    } else {
      ok =
          await service.createEvent(
            title: _titreCtrl.text.trim(),
            description: _descriptionCtrl.text.trim(),
            type: _type,
            eventDate: eventDate,
            apiDate: date.toStorage(),
            location: personne.isEmpty ? null : personne,
          ) !=
          null;
    }
    if (!mounted) return;
    setState(() => _enregistrement = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enregistrement impossible. Vérifiez votre connexion.'),
          backgroundColor: MBColors.error,
        ),
      );
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(_edition ? 'Événement mis à jour' : 'Événement ajouté')));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: Text(_edition ? 'Modifier l\'événement' : 'Nouvel événement')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, MBSpace.xxl),
          children: [
            MBFormSection(
              icon: Icons.category_outlined,
              title: 'Type',
              children: [
                Wrap(
                  spacing: MBSpace.sm,
                  runSpacing: MBSpace.sm,
                  children: [
                    for (final t in _types)
                      ChoiceChip(
                        avatar: Icon(
                          t.icone,
                          size: 18,
                          color: _type == t.type ? Colors.white : MBColors.textSecondary,
                        ),
                        label: Text(t.libelle),
                        selected: _type == t.type,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _type = t.type),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: MBSpace.lg),
            MBFormSection(
              icon: Icons.edit_note_rounded,
              title: 'L\'événement',
              children: [
                TextFormField(
                  controller: _titreCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Titre',
                    hintText: 'Ex : Baptême d\'Awa, réunion de famille…',
                    counterText: '',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Le titre est requis' : null,
                ),
                const SizedBox(height: MBSpace.md),
                DatePartiellePicker(
                  initialValue: _date,
                  hintText: 'Date',
                  requis: true,
                  onChanged: (d) => setState(() => _date = d),
                ),
                const SizedBox(height: MBSpace.md),
                TextFormField(
                  controller: _personneCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Personne concernée',
                    helperText: 'Facultatif',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: 'Choisir dans l\'arbre',
                      icon: Icon(Icons.account_tree_outlined, color: c.primary),
                      onPressed: _choisirDansArbre,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: MBSpace.lg),
            MBFormSection(
              icon: Icons.notes_rounded,
              title: 'Description',
              subtitle: 'Facultatif',
              children: [
                TextFormField(
                  controller: _descriptionCtrl,
                  minLines: 3,
                  maxLines: 8,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Ce qui s\'est passé, qui était là…'),
                ),
              ],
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
            onPressed: _enregistrement ? null : _enregistrer,
            icon: _enregistrement
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.check_rounded),
            label: Text(_edition ? 'Enregistrer' : 'Ajouter l\'événement'),
          ),
        ),
      ),
    );
  }
}

/// Écran de détails d'événement
class EventDetailsScreen extends StatelessWidget {
  final TimelineEvent event;

  const EventDetailsScreen({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(event.title),
        backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Médias
            if (event.mediaUrls.isNotEmpty)
              Container(
                height: 200,
                child: PageView.builder(
                  itemCount: event.mediaUrls.length,
                  itemBuilder: (context, index) {
                    final mediaUrl = event.mediaUrls[index];
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _buildMediaWidget(mediaUrl),
                      ),
                    );
                  },
                ),
              ),

            const SizedBox(height: 24),

            // Informations principales
            Text(
              event.title,
              style: FamilyConnectTheme.h4.copyWith(color: Theme.of(context).colorScheme.onSurface),
            ),

            const SizedBox(height: 8),

            Text(
              event.description,
              style: FamilyConnectTheme.bodyMedium.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),

            const SizedBox(height: 24),

            // Métadonnées
            _buildMetadataItem(context, 'Type', _getEventTypeLabel(event.type), Icons.category),

            _buildMetadataItem(context, 'Date', _formatDate(event.eventDate), Icons.calendar_today),

            if (event.location != null)
              _buildMetadataItem(context, 'Personne concernée', event.location!, Icons.person),

            _buildMetadataItem(
              context,
              'Importance',
              _getImportanceLabel(event.importance),
              Icons.priority_high,
            ),

            const SizedBox(height: 24),

            // Tags
            if (event.tags.isNotEmpty) ...[
              Text(
                'Tags',
                style: FamilyConnectTheme.h4.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: event.tags.map((tag) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color:
                          event.color?.withValues(alpha: 0.1) ??
                          event.defaultColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '#$tag',
                      style: FamilyConnectTheme.bodySmall.copyWith(
                        color: event.color ?? event.defaultColor,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
            ],

            // Statistiques
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    context,
                    'Réactions',
                    event.reactions.length.toString(),
                    Icons.favorite,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStatCard(
                    context,
                    'Commentaires',
                    event.comments.length.toString(),
                    Icons.chat_bubble,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStatCard(
                    context,
                    'Vues',
                    event.viewCount.toString(),
                    Icons.visibility,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(BuildContext context, String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: FamilyConnectTheme.h4.copyWith(color: Theme.of(context).colorScheme.onSurface),
          ),
          Text(
            label,
            style: FamilyConnectTheme.bodySmall.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataItem(BuildContext context, String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: FamilyConnectTheme.bodySmall.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                Text(
                  value,
                  style: FamilyConnectTheme.bodyMedium.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaWidget(String mediaUrl) {
    if (mediaUrl.startsWith('http')) {
      return Image.network(
        mediaUrl,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Theme.of(context).colorScheme.surfaceVariant,
            child: Icon(Icons.broken_image, color: Theme.of(context).colorScheme.onSurfaceVariant),
          );
        },
      );
    } else {
      return Image.file(
        File(mediaUrl),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Theme.of(context).colorScheme.surfaceVariant,
            child: Icon(Icons.broken_image, color: Theme.of(context).colorScheme.onSurfaceVariant),
          );
        },
      );
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _getEventTypeLabel(TimelineEventType type) {
    switch (type) {
      case TimelineEventType.birth:
        return 'Naissance';
      case TimelineEventType.marriage:
        return 'Mariage';
      case TimelineEventType.death:
        return 'Décès';
      case TimelineEventType.anniversary:
        return 'Anniversaire';
      case TimelineEventType.graduation:
        return 'Diplôme';
      case TimelineEventType.career:
        return 'Carrière';
      case TimelineEventType.travel:
        return 'Voyage';
      case TimelineEventType.achievement:
        return 'Réussite';
      case TimelineEventType.familyGathering:
        return 'Réunion';
      case TimelineEventType.custom:
        return 'Personnalisé';
    }
  }

  String _getImportanceLabel(TimelineEventImportance importance) {
    switch (importance) {
      case TimelineEventImportance.low:
        return 'Faible';
      case TimelineEventImportance.medium:
        return 'Moyenne';
      case TimelineEventImportance.high:
        return 'Haute';
      case TimelineEventImportance.critical:
        return 'Critique';
    }
  }
}

/// Écran des commentaires d'événement
class EventCommentsScreen extends StatefulWidget {
  final TimelineEvent event;

  const EventCommentsScreen({super.key, required this.event});

  @override
  State<EventCommentsScreen> createState() => _EventCommentsScreenState();
}

class _EventCommentsScreenState extends State<EventCommentsScreen> {
  final TimelineService _timelineService = TimelineService();
  final TextEditingController _commentController = TextEditingController();
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text('Commentaires (${widget.event.comments.length})'),
        backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: widget.event.comments.isEmpty
                ? Center(
                    child: Text(
                      'Soyez le premier à commenter !',
                      style: FamilyConnectTheme.bodyMedium.copyWith(
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: widget.event.comments.length,
                    itemBuilder: (context, index) {
                      final comment = widget.event.comments[index];
                      return _buildCommentCard(comment);
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      decoration: InputDecoration(
                        hintText: 'Ajouter un commentaire...',
                        filled: true,
                        fillColor: Theme.of(context).colorScheme.surfaceVariant,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                      minLines: 1,
                      maxLines: 4,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _isLoading ? null : _addComment,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(Icons.send, color: Theme.of(context).colorScheme.primary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentCard(TimelineComment comment) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
                child: Icon(
                  Icons.person,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          comment.userName,
                          style: FamilyConnectTheme.bodyMedium.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          comment.timeAgo,
                          style: FamilyConnectTheme.caption.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      comment.content,
                      style: FamilyConnectTheme.bodyMedium.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (comment.replies.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 40, top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: comment.replies.map(_buildReplyCard).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReplyCard(TimelineComment reply) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
            child: Icon(
              Icons.person,
              size: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      reply.userName,
                      style: FamilyConnectTheme.bodySmall.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      reply.timeAgo,
                      style: FamilyConnectTheme.caption.copyWith(
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
                Text(
                  reply.content,
                  style: FamilyConnectTheme.bodySmall.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addComment() async {
    final content = _commentController.text.trim();
    if (content.isEmpty) return;

    setState(() => _isLoading = true);
    final success = await _timelineService.addComment(widget.event.id, content);
    setState(() => _isLoading = false);

    if (success) {
      _commentController.clear();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }
}
