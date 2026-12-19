import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/mb_theme.dart';
import '../widgets/mb/mb_components.dart';
import '../models/activity_log.dart';
import '../services/activity_service.dart';

/// Journal d'activité familiale (équivalent de historique.component.ts côté web).
class HistoriqueScreen extends StatefulWidget {
  const HistoriqueScreen({super.key});

  @override
  State<HistoriqueScreen> createState() => _HistoriqueScreenState();
}

class _HistoriqueScreenState extends State<HistoriqueScreen> {
  final ActivityService _activityService = ActivityService();
  final ScrollController _scrollController = ScrollController();
  final List<ActivityLogEntry> _entries = [];
  int _page = 1;
  int _totalPages = 1;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _load(1);
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_isLoadingMore || _page >= _totalPages) return;
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      _load(_page + 1);
    }
  }

  Future<void> _load(int page) async {
    setState(() {
      if (page == 1) {
        _isLoading = true;
        _hasError = false;
      } else {
        _isLoadingMore = true;
      }
    });

    final result = await _activityService.getActivity(page: page);
    if (!mounted) return;
    setState(() {
      if (page == 1) {
        _entries.clear();
        _hasError = result.erreur;
      }
      _entries.addAll(result.entries);
      _page = result.page;
      _totalPages = result.totalPages;
      _isLoading = false;
      _isLoadingMore = false;
    });
  }

  String _formatDate(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inSeconds < 60) return "À l'instant";
    if (diff.inMinutes < 60) return 'Il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Il y a ${diff.inHours} h';
    return DateFormat('HH:mm', 'fr_FR').format(date);
  }

  /// Titre du jour : « Aujourd'hui », « Hier » ou la date.
  String _jour(DateTime d) {
    final now = DateTime.now();
    final jour = DateTime(d.year, d.month, d.day);
    final ecart = DateTime(now.year, now.month, now.day).difference(jour).inDays;
    if (ecart == 0) return 'Aujourd\'hui';
    if (ecart == 1) return 'Hier';
    return DateFormat(d.year == now.year ? 'EEEE d MMMM' : 'd MMMM yyyy', 'fr_FR').format(d);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: const Text('Historique')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _load(1),
              child: _entries.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 80),
                        _hasError
                            ? MBEmptyState(
                                icon: Icons.cloud_off_rounded,
                                title: 'Chargement impossible',
                                message: 'Vérifiez votre connexion internet.',
                                actionLabel: 'Réessayer',
                                onAction: () => _load(1),
                              )
                            : const MBEmptyState(
                                icon: Icons.history_rounded,
                                title: 'Aucune activité pour le moment',
                                message:
                                    'Les ajouts et modifications de la famille apparaîtront ici.',
                              ),
                      ],
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(
                        MBSpace.page,
                        MBSpace.sm,
                        MBSpace.page,
                        MBSpace.xxl,
                      ),
                      itemCount: _entries.length + (_isLoadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= _entries.length) {
                          return const Padding(
                            padding: EdgeInsets.all(MBSpace.lg),
                            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                          );
                        }
                        final e = _entries[index];
                        final local = e.createdAt.toLocal();
                        final nouveauJour =
                            index == 0 ||
                            _jour(_entries[index - 1].createdAt.toLocal()) != _jour(local);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (nouveauJour)
                              Padding(
                                padding: EdgeInsets.only(
                                  top: index == 0 ? 0 : MBSpace.lg,
                                  bottom: MBSpace.sm,
                                  left: 4,
                                ),
                                child: Text(
                                  _jour(local).toUpperCase(),
                                  style: MBText.overline.copyWith(color: c.primary),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: MBSpace.sm),
                              child: _buildEntry(e),
                            ),
                          ],
                        );
                      },
                    ),
            ),
    );
  }

  Widget _buildEntry(ActivityLogEntry entry) {
    final label = labelFor(entry);
    final cible = entry.cibleNom;
    return MBCard(
      padding: const EdgeInsets.all(MBSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: label.color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(label.icon, size: 18, color: label.color),
          ),
          const SizedBox(width: MBSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    style: MBText.body,
                    children: [
                      TextSpan(
                        text: entry.auteurNom ?? 'Un membre',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: ' ${label.label}'),
                      if (cible.isNotEmpty)
                        TextSpan(
                          text: ' $cible',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(_formatDate(entry.createdAt.toLocal()), style: MBText.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
