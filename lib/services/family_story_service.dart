import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/family_story.dart';
import 'api_service.dart';

/// Service pour gérer les stories familiales, synchronisées avec l'API
/// (mam_buudu-api, endpoints /api/stories et /api/uploads/story-media).
class FamilyStoryService {
  static final FamilyStoryService _instance = FamilyStoryService._internal();
  factory FamilyStoryService() => _instance;
  FamilyStoryService._internal();

  final List<FamilyStory> _stories = [];
  final StreamController<List<FamilyStory>> _storiesController =
      StreamController<List<FamilyStory>>.broadcast();

  List<FamilyStory> get stories => List.unmodifiable(_stories);
  Stream<List<FamilyStory>> get storiesStream => _storiesController.stream;

  Future<void> initialize() async {
    await refresh();
  }

  /// Oublie les stories en mémoire (déconnexion, changement de famille).
  void vider() {
    _stories.clear();
    _storiesController.add(_stories);
  }

  /// Recharge la liste des stories actives de la famille depuis l'API.
  Future<void> refresh() async {
    try {
      final response = await ApiService.get('/api/stories?limit=50');
      if (response.statusCode != 200) return;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final data = body['data'] as List? ?? [];
      _stories.clear();
      for (final j in data) {
        try {
          _stories.add(FamilyStory.fromApiJson(j as Map<String, dynamic>));
        } catch (e) {
          // Une story malformée ne doit pas faire échouer tout le chargement.
          debugPrint('Story ignorée (parsing invalide): $e');
        }
      }
      _storiesController.add(_stories);
    } catch (e) {
      debugPrint('Erreur lors du chargement des stories: $e');
    }
  }

  /// Crée une story : upload du média local puis création côté API.
  Future<FamilyStory?> createStory({
    required String mediaUrl,
    required StoryMediaType mediaType,
    required String caption,
    StoryPrivacy privacy = StoryPrivacy.family,
    List<String>? allowedViewerIds,
    StoryFilter filter = StoryFilter.none,
    String? tag,
    List<String>? notifyUserIds,
    String? titre,
    // Faux par défaut : comme sur le web, la story reste dans les archives.
    bool ephemere = false,
  }) async {
    try {
      final uploaded = mediaType == StoryMediaType.audio
          ? await ApiService.uploadStoryAudio(File(mediaUrl))
          : await ApiService.uploadStoryMedia(File(mediaUrl));
      if (uploaded == null) {
        debugPrint('Erreur lors de l\'upload du média de la story');
        return null;
      }

      final response = await ApiService.post('/api/stories', {
        'caption': caption,
        if (titre != null && titre.isNotEmpty) 'titre': titre,
        'mediaUrl': uploaded['mediaUrl'],
        'mediaType': uploaded['mediaType'],
        'privacy': privacy.name,
        if (ephemere)
          'expiresAt': DateTime.now().add(const Duration(hours: 24)).toUtc().toIso8601String(),
        if (tag != null) 'tag': tag,
        // notifyUserIds absent/null = notifier toute la famille (comportement API par défaut).
        if (notifyUserIds != null) 'notifyUserIds': notifyUserIds,
      });
      if (response.statusCode != 201) return null;

      final story = FamilyStory.fromApiJson(jsonDecode(response.body) as Map<String, dynamic>);
      _stories.insert(0, story);
      _storiesController.add(_stories);
      debugPrint('Story créée avec succès: ${story.id}');
      return story;
    } catch (e) {
      debugPrint('Erreur lors de la création de la story: $e');
      return null;
    }
  }

  /// Marque une story comme vue.
  Future<void> markStoryAsViewed(String storyId) async {
    try {
      await ApiService.post('/api/stories/$storyId/view', {});

      final index = _stories.indexWhere((s) => s.id == storyId);
      if (index != -1 && !_stories[index].isViewedByCurrentUser) {
        _stories[index] = _stories[index].copyWith(
          isViewedByCurrentUser: true,
          viewCount: _stories[index].viewCount + 1,
        );
        _storiesController.add(_stories);
      }
    } catch (e) {
      debugPrint('Erreur lors du marquage de la story comme vue: $e');
    }
  }

  /// Ajoute (ou remplace) sa réaction sur une story.
  Future<void> addReaction(String storyId, String emoji) async {
    try {
      final response = await ApiService.post('/api/stories/$storyId/react', {'emoji': emoji});
      if (response.statusCode != 204) return;

      final index = _stories.indexWhere((s) => s.id == storyId);
      if (index != -1) {
        _stories[index] = _stories[index].copyWith(
          apiReactionsCount: (_stories[index].apiReactionsCount ?? 0) + 1,
        );
        _storiesController.add(_stories);
      }
    } catch (e) {
      debugPrint('Erreur lors de l\'ajout de réaction: $e');
    }
  }

  /// Recharge l'arbre des commentaires (avec réponses) d'une story.
  Future<void> fetchComments(String storyId) async {
    try {
      final response = await ApiService.get('/api/stories/$storyId/comments');
      if (response.statusCode != 200) return;
      final list = jsonDecode(response.body) as List<dynamic>;
      final comments = list
          .map((j) => StoryComment.fromApiJson(j as Map<String, dynamic>))
          .toList();
      final totalCount = comments.fold<int>(0, (sum, c) => sum + 1 + c.replies.length);

      final index = _stories.indexWhere((s) => s.id == storyId);
      if (index != -1) {
        _stories[index] = _stories[index].copyWith(
          comments: comments,
          apiCommentsCount: totalCount,
        );
        _storiesController.add(_stories);
      }
    } catch (e) {
      debugPrint('Erreur lors du chargement des commentaires: $e');
    }
  }

  /// Ajoute un commentaire (ou une réponse via [parentId]) à une story.
  Future<void> addComment(String storyId, String content, {String? parentId}) async {
    try {
      final response = await ApiService.post('/api/stories/$storyId/comments', {
        'content': content,
        if (parentId != null) 'parentId': parentId,
      });
      if (response.statusCode != 201) return;

      // Recharge l'arbre complet (commentaires + réponses) pour rester cohérent
      // avec ce que le serveur a réellement enregistré.
      await fetchComments(storyId);
    } catch (e) {
      debugPrint('Erreur lors de l\'ajout de commentaire: $e');
    }
  }

  /// Supprime sa propre story.
  Future<void> deleteStory(String storyId) async {
    try {
      final response = await ApiService.delete('/api/stories/$storyId');
      if (response.statusCode != 204) return;

      _stories.removeWhere((s) => s.id == storyId);
      _storiesController.add(_stories);
    } catch (e) {
      debugPrint('Erreur lors de la suppression de la story: $e');
    }
  }

  /// Obtenir les stories non vues de l'utilisateur courant
  List<FamilyStory> getUnviewedStories() {
    return _stories.where((story) => !story.isViewed && !story.isExpired).toList();
  }

  /// Obtenir les stories créées par l'utilisateur courant
  Future<List<FamilyStory>> getMyStories() async {
    final userId = await ApiService.getCurrentUserId();
    if (userId == null) return [];
    return _stories.where((story) => story.creatorId == userId && !story.isExpired).toList();
  }

  /// Prendre une photo pour une story
  Future<String?> takePhoto() async {
    try {
      final picker = ImagePicker();
      final XFile? photo = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1080,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (photo == null) return null;
      final directory = await getApplicationDocumentsDirectory();
      final fileName = 'story_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final savedFile = File(path.join(directory.path, fileName));
      await File(photo.path).copy(savedFile.path);
      return savedFile.path;
    } catch (e) {
      debugPrint('Erreur lors de la prise de photo: $e');
      return null;
    }
  }

  /// Choisir une vidéo pour une story
  Future<String?> pickVideo() async {
    try {
      final picker = ImagePicker();
      final XFile? video = await picker.pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(seconds: 30),
      );
      if (video == null) return null;
      final directory = await getApplicationDocumentsDirectory();
      final fileName = 'story_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final savedFile = File(path.join(directory.path, fileName));
      await File(video.path).copy(savedFile.path);
      return savedFile.path;
    } catch (e) {
      debugPrint('Erreur lors de l\'enregistrement vidéo: $e');
      return null;
    }
  }

  /// Choisir une photo depuis la galerie
  Future<String?> pickPhotoFromGallery() async {
    try {
      final picker = ImagePicker();
      final XFile? photo = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (photo == null) return null;
      final directory = await getApplicationDocumentsDirectory();
      final fileName = 'story_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final savedFile = File(path.join(directory.path, fileName));
      await File(photo.path).copy(savedFile.path);
      return savedFile.path;
    } catch (e) {
      debugPrint('Erreur lors du choix de photo: $e');
      return null;
    }
  }

  /// Applique un filtre à une image — non supporté côté API, retourne le chemin inchangé.
  Future<String> applyFilter(String imagePath, StoryFilter filter) async {
    return imagePath;
  }

  Map<String, dynamic> getStoryStats() {
    final activeStories = _stories.where((s) => !s.isExpired).toList();
    final totalViews = activeStories.fold<int>(0, (sum, story) => sum + story.viewCount);
    final totalReactions = activeStories.fold<int>(
      0,
      (sum, story) => sum + story.displayReactionsCount,
    );
    final totalComments = activeStories.fold<int>(
      0,
      (sum, story) => sum + story.displayCommentsCount,
    );

    return {
      'activeStories': activeStories.length,
      'totalViews': totalViews,
      'totalReactions': totalReactions,
      'totalComments': totalComments,
      'averageViewsPerStory': activeStories.isNotEmpty ? totalViews / activeStories.length : 0,
    };
  }

  void dispose() {
    _storiesController.close();
  }
}
