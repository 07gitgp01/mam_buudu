import 'package:flutter/material.dart';
import '../theme/family_connect_theme.dart';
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
        _hasError = result.entries.isEmpty && result.totalPages == 1 && result.page == 1;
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
    if (diff.inDays < 7) return 'Il y a ${diff.inDays} j';
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Scaffold(
      appBar: AppBar(title: const Text('Historique familial')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _hasError
              ? Center(
                  child: Text(
                    "Impossible de charger l'historique.",
                    style: FamilyConnectTheme.bodyMedium.copyWith(color: onSurface.withValues(alpha: 0.6)),
                  ),
                )
              : _entries.isEmpty
                  ? Center(
                      child: Text(
                        'Aucune activité pour le moment',
                        style: FamilyConnectTheme.bodyMedium.copyWith(color: onSurface.withValues(alpha: 0.6)),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () => _load(1),
                      child: ListView.separated(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _entries.length + (_isLoadingMore ? 1 : 0),
                        separatorBuilder: (context, index) => const SizedBox(height: 4),
                        itemBuilder: (context, index) {
                          if (index >= _entries.length) {
                            return const Center(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            );
                          }
                          return _buildEntry(_entries[index], onSurface);
                        },
                      ),
                    ),
    );
  }

  Widget _buildEntry(ActivityLogEntry entry, Color onSurface) {
    final label = labelFor(entry);
    final cible = entry.cibleNom;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: label.color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(label.icon, size: 18, color: label.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: entry.auteurNom ?? 'Un membre',
                        style: FamilyConnectTheme.bodyMedium.copyWith(color: onSurface, fontWeight: FontWeight.w600),
                      ),
                      TextSpan(
                        text: ' ${label.label}',
                        style: FamilyConnectTheme.bodyMedium.copyWith(color: onSurface.withValues(alpha: 0.85)),
                      ),
                      if (cible.isNotEmpty)
                        TextSpan(
                          text: ' $cible',
                          style: FamilyConnectTheme.bodyMedium.copyWith(color: onSurface, fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatDate(entry.createdAt),
                  style: FamilyConnectTheme.caption.copyWith(color: onSurface.withValues(alpha: 0.5)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
