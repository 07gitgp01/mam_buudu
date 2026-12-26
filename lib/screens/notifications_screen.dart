import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';
import '../theme/mb_theme.dart';
import '../widgets/mb/mb_components.dart';
import 'person_detail_screen.dart';

/// Notifications de l'utilisateur (anniversaires, nouveaux membres,
/// stories, événements…), comme sur le web.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _liste = [];
  bool _chargement = true;
  bool _erreur = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final r = await ApiService.getNotifications();
    if (!mounted) return;
    setState(() {
      _chargement = false;
      _erreur = r == null;
      _liste = r?.liste ?? _liste;
    });
  }

  int get _nonLues => _liste.where((n) => n['lue'] != true).length;

  Future<void> _toutLire() async {
    setState(() {
      for (final n in _liste) {
        n['lue'] = true;
      }
    });
    await ApiService.toutLireNotifications();
  }

  Future<void> _ouvrir(Map<String, dynamic> n) async {
    if (n['lue'] != true) {
      setState(() => n['lue'] = true);
      ApiService.lireNotification(n['id'] as String);
    }
    final data = n['data'] is Map ? Map<String, dynamic>.from(n['data'] as Map) : null;
    final personneId = data?['personneId'] as String?;
    if (personneId != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PersonDetailScreen(personneId: personneId)),
      );
    }
  }

  Future<void> _supprimer(Map<String, dynamic> n) async {
    final index = _liste.indexOf(n);
    setState(() => _liste.remove(n));
    final ok = await ApiService.supprimerNotification(n['id'] as String);
    if (!ok && mounted) {
      setState(() => _liste.insert(index, n));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Suppression impossible')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (_nonLues > 0) TextButton(onPressed: _toutLire, child: const Text('Tout marquer lu')),
        ],
      ),
      body: RefreshIndicator(onRefresh: _charger, child: _corps(c)),
    );
  }

  Widget _corps(MBThemeColors c) {
    if (_chargement) return const Center(child: CircularProgressIndicator());
    if (_liste.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 80),
          _erreur
              ? MBEmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Connexion impossible',
                  message: 'Vérifiez votre connexion internet.',
                  actionLabel: 'Réessayer',
                  onAction: () {
                    setState(() => _chargement = true);
                    _charger();
                  },
                )
              : const MBEmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'Rien de nouveau',
                  message: 'Les anniversaires et les nouveautés de la famille apparaîtront ici.',
                ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, MBSpace.xxl),
      itemCount: _liste.length,
      separatorBuilder: (_, __) => const SizedBox(height: MBSpace.sm),
      itemBuilder: (_, i) {
        final n = _liste[i];
        return Dismissible(
          key: ValueKey(n['id']),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: MBSpace.xl),
            decoration: BoxDecoration(
              color: MBColors.errorBg,
              borderRadius: BorderRadius.circular(MBRadius.card),
            ),
            child: const Icon(Icons.delete_outline_rounded, color: MBColors.error),
          ),
          onDismissed: (_) => _supprimer(n),
          child: _Carte(notification: n, onTap: () => _ouvrir(n)),
        );
      },
    );
  }
}

class _Carte extends StatelessWidget {
  final Map<String, dynamic> notification;
  final VoidCallback onTap;
  const _Carte({required this.notification, required this.onTap});

  static (IconData, Color, Color) _style(String? type) => switch (type) {
    'anniversaire' => (Icons.cake_outlined, MBColors.pink, MBColors.pinkBg),
    'nouveau_membre' ||
    'nouveau_membre_arbre' ||
    'bienvenue' => (Icons.person_add_alt_1_outlined, MBColors.success, MBColors.successBg),
    'nouvelle_story' ||
    'reaction_story' ||
    'commentaire_story' => (Icons.auto_stories_outlined, MBColors.terre, MBColors.terreSoft),
    'nouvelle_union' => (Icons.favorite_border_rounded, MBColors.pink, MBColors.pinkBg),
    'nouvel_evenement' => (Icons.event_outlined, MBColors.warning, MBColors.warningBg),
    'photo_ajoutee' => (Icons.photo_outlined, MBColors.terre, MBColors.terreSoft),
    _ => (Icons.notifications_none_rounded, MBColors.textSecondary, MBColors.bgNeutral),
  };

  String _quand(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'À l\'instant';
    if (diff.inHours < 1) return 'Il y a ${diff.inMinutes} min';
    if (diff.inDays < 1) return 'Il y a ${diff.inHours} h';
    if (diff.inDays < 7) return 'Il y a ${diff.inDays} j';
    return DateFormat('d MMM yyyy', 'fr_FR').format(d);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final lue = notification['lue'] == true;
    final (icone, couleur, fond) = _style(notification['type'] as String?);
    return MBCard(
      onTap: onTap,
      color: lue ? MBColors.surface : c.primaryBg,
      border: Border.all(color: lue ? MBColors.borderLight : c.primaryBorder),
      padding: const EdgeInsets.all(MBSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: fond, shape: BoxShape.circle),
            child: Icon(icone, color: couleur, size: 22),
          ),
          const SizedBox(width: MBSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        notification['titre'] as String? ?? '',
                        style: MBText.title.copyWith(
                          fontWeight: lue ? FontWeight.w500 : FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!lue)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  notification['message'] as String? ?? '',
                  style: MBText.body.copyWith(color: MBColors.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  _quand(notification['createdAt'] as String?),
                  style: MBText.bodySmall.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
