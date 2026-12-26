import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../theme/mb_theme.dart';
import '../widgets/mb/mb_components.dart';
import 'person_detail_screen.dart';
import '../models/photo.dart';
import '../services/photo_service.dart';

/// Galerie photo familiale : toutes les photos de la famille, paginées
/// (équivalent de galerie.component.ts côté web).
class GalerieScreen extends StatefulWidget {
  const GalerieScreen({super.key});

  @override
  State<GalerieScreen> createState() => _GalerieScreenState();
}

class _GalerieScreenState extends State<GalerieScreen> {
  final PhotoService _photoService = PhotoService();
  final ScrollController _scrollController = ScrollController();
  final List<Photo> _photos = [];
  int _page = 1;
  int _totalPages = 1;
  int _total = 0;
  bool _isLoading = true;
  bool _isLoadingMore = false;

  @override
  void initState() {
    super.initState();
    _loadPage(1);
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_isLoadingMore || _page >= _totalPages) return;
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 300) {
      _loadPage(_page + 1);
    }
  }

  Future<void> _loadPage(int page) async {
    setState(() => page == 1 ? _isLoading = true : _isLoadingMore = true);
    final result = await _photoService.getGalerie(page: page);
    if (!mounted) return;
    setState(() {
      if (page == 1) _photos.clear();
      _photos.addAll(result.photos);
      _page = result.page;
      _totalPages = result.totalPages;
      _total = result.total;
      _isLoading = false;
      _isLoadingMore = false;
    });
  }

  Future<void> _refresh() => _loadPage(1);

  void _openPhoto(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _GaleriePhotoViewer(photos: _photos, initialIndex: index),
      ),
    );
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
      appBar: AppBar(title: Text(_isLoading || _total == 0 ? 'Galerie' : 'Galerie ($_total)')),
      body: _isLoading
          ? GridView.count(
              crossAxisCount: 3,
              padding: const EdgeInsets.all(MBSpace.page),
              crossAxisSpacing: 6,
              mainAxisSpacing: 6,
              children: List.generate(
                9,
                (_) => const MBSkeleton(height: double.infinity, radius: MBRadius.md),
              ),
            )
          : RefreshIndicator(
              onRefresh: _refresh,
              child: _photos.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 80),
                        MBEmptyState(
                          icon: Icons.photo_library_outlined,
                          title: 'Aucune photo pour le moment',
                          message: 'Ajoutez des photos depuis l\'album d\'un membre, sur sa fiche.',
                        ),
                      ],
                    )
                  : GridView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(
                        MBSpace.page,
                        MBSpace.sm,
                        MBSpace.page,
                        MBSpace.xxl,
                      ),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 6,
                        mainAxisSpacing: 6,
                      ),
                      itemCount: _photos.length + (_isLoadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= _photos.length) {
                          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                        }
                        final photo = _photos[index];
                        return InkWell(
                          onTap: () => _openPhoto(index),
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
            ),
    );
  }
}

/// Viewer plein écran avec légende/date/lieu/personne, navigable par swipe.
class _GaleriePhotoViewer extends StatefulWidget {
  final List<Photo> photos;
  final int initialIndex;

  const _GaleriePhotoViewer({required this.photos, required this.initialIndex});

  @override
  State<_GaleriePhotoViewer> createState() => _GaleriePhotoViewerState();
}

class _GaleriePhotoViewerState extends State<_GaleriePhotoViewer> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_currentIndex + 1} / ${widget.photos.length}'),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: widget.photos.length,
              onPageChanged: (i) => setState(() => _currentIndex = i),
              itemBuilder: (context, index) {
                final photo = widget.photos[index];
                return InteractiveViewer(
                  child: Center(
                    child: CachedNetworkImage(imageUrl: photo.url, fit: BoxFit.contain),
                  ),
                );
              },
            ),
          ),
          _buildInfoBar(widget.photos[_currentIndex]),
        ],
      ),
    );
  }

  Widget _buildInfoBar(Photo photo) {
    final hasInfo = photo.caption != null || photo.personneNom != null || photo.lieuPrise != null;
    if (!hasInfo) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: Colors.black,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (photo.personneNom != null)
            InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PersonDetailScreen(personneId: photo.personneId)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.person, size: 16, color: Colors.white70),
                  const SizedBox(width: 6),
                  Text(
                    photo.personneNom!,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 18, color: Colors.white54),
                ],
              ),
            ),
          if (photo.caption != null) ...[
            const SizedBox(height: 6),
            Text(photo.caption!, style: const TextStyle(color: Colors.white70)),
          ],
          if (photo.lieuPrise != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.location_on, size: 14, color: Colors.white54),
                const SizedBox(width: 4),
                Text(photo.lieuPrise!, style: const TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
