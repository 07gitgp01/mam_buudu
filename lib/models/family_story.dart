import 'package:flutter/material.dart';

/// Modèle pour les stories familiales temporaires
class FamilyStory {
  final String id;
  final String creatorId;
  final String creatorName;
  final String? creatorAvatar;
  final String mediaUrl;
  final StoryMediaType mediaType;
  final String caption;
  final DateTime createdAt;
  final DateTime expiresAt;
  final List<String> viewerIds;
  final List<String>? allowedViewerIds; // null = public pour la famille
  final StoryPrivacy privacy;
  final StoryFilter? filter;
  final List<StoryReaction> reactions;
  final List<StoryComment> comments;
  final bool isViewedByCurrentUser;
  final int viewCount;
  // L'API renvoie des compteurs agrégés (pas les listes complètes) sur /api/stories ;
  // ces champs priment sur reactions.length/comments.length quand renseignés.
  final int? apiReactionsCount;
  final int? apiCommentsCount;
  final String? tag;
  final String? titre; // facultatif, comme sur le web

  const FamilyStory({
    required this.id,
    required this.creatorId,
    required this.creatorName,
    this.creatorAvatar,
    required this.mediaUrl,
    required this.mediaType,
    required this.caption,
    required this.createdAt,
    required this.expiresAt,
    required this.viewerIds,
    this.allowedViewerIds,
    required this.privacy,
    this.filter,
    this.reactions = const [],
    this.comments = const [],
    this.isViewedByCurrentUser = false,
    this.viewCount = 0,
    this.apiReactionsCount,
    this.apiCommentsCount,
    this.tag,
    this.titre,
  });

  int get displayReactionsCount => apiReactionsCount ?? reactions.length;
  int get displayCommentsCount => apiCommentsCount ?? comments.length;

  /// Construit une story depuis la réponse de l'API mam_buudu-api
  /// (GET/POST /api/stories — voir shapeStory côté backend).
  factory FamilyStory.fromApiJson(Map<String, dynamic> json) {
    final reactionCounts = Map<String, dynamic>.from(json['reactions'] as Map? ?? {});
    final totalReactions = reactionCounts.values.fold<int>(0, (sum, c) => sum + (c as int));

    return FamilyStory(
      id: json['id'] as String,
      creatorId: json['auteurId'] as String,
      creatorName: '${json['auteurPrenom'] ?? ''} ${json['auteurNom'] ?? ''}'.trim(),
      creatorAvatar: json['auteurAvatar'] as String?,
      mediaUrl: json['mediaUrl'] as String? ?? '',
      mediaType: StoryMediaType.values.firstWhere(
        (e) => e.name == json['mediaType'],
        orElse: () => StoryMediaType.photo,
      ),
      caption: json['caption'] as String? ?? '',
      titre: json['titre'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      expiresAt: json['expiresAt'] != null
          ? DateTime.parse(json['expiresAt'] as String)
          : DateTime.now().add(const Duration(days: 3650)),
      viewerIds: const [],
      privacy: StoryPrivacy.values.firstWhere(
        (e) => e.name == json['privacy'],
        orElse: () => StoryPrivacy.family,
      ),
      isViewedByCurrentUser: json['isViewedByMe'] as bool? ?? false,
      viewCount: json['viewCount'] as int? ?? 0,
      apiReactionsCount: totalReactions,
      apiCommentsCount: json['commentairesCount'] as int? ?? 0,
      tag: json['tag'] as String?,
    );
  }

  factory FamilyStory.fromJson(Map<String, dynamic> json) {
    // Validation des champs obligatoires
    if (!json.containsKey('id') || json['id'] == null) {
      throw ArgumentError('Le champ "id" est manquant dans le JSON');
    }
    if (!json.containsKey('creatorId') || json['creatorId'] == null) {
      throw ArgumentError('Le champ "creatorId" est manquant dans le JSON');
    }
    if (!json.containsKey('creatorName') || json['creatorName'] == null) {
      throw ArgumentError('Le champ "creatorName" est manquant dans le JSON');
    }
    if (!json.containsKey('mediaUrl') || json['mediaUrl'] == null) {
      throw ArgumentError('Le champ "mediaUrl" est manquant dans le JSON');
    }
    if (!json.containsKey('createdAt') || json['createdAt'] == null) {
      throw ArgumentError('Le champ "createdAt" est manquant dans le JSON');
    }
    if (!json.containsKey('expiresAt') || json['expiresAt'] == null) {
      throw ArgumentError('Le champ "expiresAt" est manquant dans le JSON');
    }

    return FamilyStory(
      id: json['id'] as String,
      creatorId: json['creatorId'] as String,
      creatorName: json['creatorName'] as String,
      creatorAvatar: json['creatorAvatar'] as String?,
      mediaUrl: json['mediaUrl'] as String,
      mediaType: StoryMediaType.values.firstWhere(
        (e) => e.toString() == 'StoryMediaType.${json['mediaType']}',
        orElse: () => StoryMediaType.photo,
      ),
      caption: json['caption'] as String? ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String),
      expiresAt: DateTime.parse(json['expiresAt'] as String),
      viewerIds: List<String>.from(json['viewerIds'] as List? ?? []),
      allowedViewerIds: json['allowedViewerIds'] != null 
          ? List<String>.from(json['allowedViewerIds'] as List)
          : null,
      privacy: StoryPrivacy.values.firstWhere(
        (e) => e.toString() == 'StoryPrivacy.${json['privacy']}',
        orElse: () => StoryPrivacy.family,
      ),
      filter: json['filter'] != null 
          ? StoryFilter.values.firstWhere(
              (e) => e.toString() == 'StoryFilter.${json['filter']}',
              orElse: () => StoryFilter.none,
            )
          : null,
      reactions: (json['reactions'] as List?)
          ?.map((r) => StoryReaction.fromJson(r as Map<String, dynamic>))
          .toList() ?? [],
      comments: (json['comments'] as List?)
          ?.map((c) => StoryComment.fromJson(c as Map<String, dynamic>))
          .toList() ?? [],
      isViewedByCurrentUser: json['isViewedByCurrentUser'] as bool? ?? false,
      viewCount: json['viewCount'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'creatorId': creatorId,
      'creatorName': creatorName,
      'creatorAvatar': creatorAvatar,
      'mediaUrl': mediaUrl,
      'mediaType': mediaType.toString().split('.').last,
      'caption': caption,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'viewerIds': viewerIds,
      'allowedViewerIds': allowedViewerIds,
      'privacy': privacy.toString().split('.').last,
      'filter': filter?.toString().split('.').last,
      'reactions': reactions.map((r) => r.toJson()).toList(),
      'comments': comments.map((c) => c.toJson()).toList(),
      'isViewedByCurrentUser': isViewedByCurrentUser,
      'viewCount': viewCount,
    };
  }

  FamilyStory copyWith({
    String? id,
    String? creatorId,
    String? creatorName,
    String? creatorAvatar,
    String? mediaUrl,
    StoryMediaType? mediaType,
    String? caption,
    DateTime? createdAt,
    DateTime? expiresAt,
    List<String>? viewerIds,
    List<String>? allowedViewerIds,
    StoryPrivacy? privacy,
    StoryFilter? filter,
    List<StoryReaction>? reactions,
    List<StoryComment>? comments,
    bool? isViewedByCurrentUser,
    int? viewCount,
    int? apiReactionsCount,
    int? apiCommentsCount,
  }) {
    return FamilyStory(
      id: id ?? this.id,
      creatorId: creatorId ?? this.creatorId,
      creatorName: creatorName ?? this.creatorName,
      creatorAvatar: creatorAvatar ?? this.creatorAvatar,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType ?? this.mediaType,
      caption: caption ?? this.caption,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      viewerIds: viewerIds ?? this.viewerIds,
      allowedViewerIds: allowedViewerIds ?? this.allowedViewerIds,
      privacy: privacy ?? this.privacy,
      filter: filter ?? this.filter,
      reactions: reactions ?? this.reactions,
      comments: comments ?? this.comments,
      isViewedByCurrentUser: isViewedByCurrentUser ?? this.isViewedByCurrentUser,
      viewCount: viewCount ?? this.viewCount,
      apiReactionsCount: apiReactionsCount ?? this.apiReactionsCount,
      apiCommentsCount: apiCommentsCount ?? this.apiCommentsCount,
      tag: tag,
      titre: titre,
    );
  }

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get isViewed => isViewedByCurrentUser;
  Duration get timeRemaining => expiresAt.difference(DateTime.now());
  bool get isExpiringSoon => timeRemaining.inHours < 2;
  bool get hasMedia => mediaUrl.isNotEmpty;
}

/// Types de médias pour les stories
enum StoryMediaType {
  photo,
  video,
  boomerang,
  superzoom,
  audio,
  text,
}

/// Niveaux de confidentialité des stories
enum StoryPrivacy {
  family,      // Visible par toute la famille
  custom,      // Visible par certaines personnes seulement
  private,     // Visible par le créateur seulement
}

/// Filtres disponibles pour les stories
enum StoryFilter {
  none,
  vintage,
  blackAndWhite,
  sepia,
  warm,
  cool,
  familyGold,
  nostalgia,
}

/// Réaction à une story
class StoryReaction {
  final String id;
  final String storyId;
  final String userId;
  final String userName;
  final String emoji;
  final DateTime createdAt;

  const StoryReaction({
    required this.id,
    required this.storyId,
    required this.userId,
    required this.userName,
    required this.emoji,
    required this.createdAt,
  });

  factory StoryReaction.fromJson(Map<String, dynamic> json) {
    return StoryReaction(
      id: json['id'] as String,
      storyId: json['storyId'] as String,
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      emoji: json['emoji'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'storyId': storyId,
      'userId': userId,
      'userName': userName,
      'emoji': emoji,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}

/// Commentaire sur une story
class StoryComment {
  final String id;
  final String storyId;
  final String userId;
  final String userName;
  final String? userAvatar;
  final String content;
  final DateTime createdAt;
  final List<StoryComment> replies;
  final String? parentId;

  const StoryComment({
    required this.id,
    required this.storyId,
    required this.userId,
    required this.userName,
    this.userAvatar,
    required this.content,
    required this.createdAt,
    this.replies = const [],
    this.parentId,
  });

  /// Construit un commentaire (avec ses réponses imbriquées) depuis
  /// GET/POST /api/stories/:id/comments — voir mam_buudu-api/src/routes/stories.ts.
  factory StoryComment.fromApiJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>?;
    return StoryComment(
      id: json['id'] as String,
      storyId: json['storyId'] as String,
      userId: json['userId'] as String,
      userName: user != null ? '${user['prenom'] ?? ''} ${user['nom'] ?? ''}'.trim() : 'Utilisateur',
      content: json['content'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      parentId: json['parentId'] as String?,
      replies: (json['replies'] as List?)
              ?.map((r) => StoryComment.fromApiJson(r as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  factory StoryComment.fromJson(Map<String, dynamic> json) {
    return StoryComment(
      id: json['id'] as String,
      storyId: json['storyId'] as String,
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      userAvatar: json['userAvatar'] as String?,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      replies: (json['replies'] as List?)
          ?.map((r) => StoryComment.fromJson(r as Map<String, dynamic>))
          .toList() ?? [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'storyId': storyId,
      'userId': userId,
      'userName': userName,
      'userAvatar': userAvatar,
      'content': content,
      'createdAt': createdAt.toIso8601String(),
      'replies': replies.map((r) => r.toJson()).toList(),
    };
  }
}

/// Collection de réactions disponibles
class StoryReactions {
  static const List<String> availableEmojis = [
    'heart', 'love', 'haha', 'wow', 'sad', 'angry',
    'fire', 'clap', 'pray', 'thumbsup', 'thumbsdown',
    'eyes', 'celebration', 'family', 'photo', 'video'
  ];

  static const Map<String, String> emojiMap = {
    'heart': 'heart',
    'love': 'love',
    'haha': 'haha',
    'wow': 'wow',
    'sad': 'sad',
    'angry': 'angry',
    'fire': 'fire',
    'clap': 'clap',
    'pray': 'pray',
    'thumbsup': 'thumbsup',
    'thumbsdown': 'thumbsdown',
    'eyes': 'eyes',
    'celebration': 'celebration',
    'family': 'family',
    'photo': 'photo',
    'video': 'video',
  };
}

/// Tags de story, alignés sur mam-buudu-web (STORY_TAGS / STORY_TAG_COLORS).
class StoryTags {
  static const List<String> values = [
    'Souvenir', 'Événement', 'Culture', 'Succès', 'Patrimoine', 'Naissance', 'Autre',
  ];

  static const Map<String, Color> colors = {
    'Souvenir': Color(0xFF2563EB),
    'Événement': Color(0xFF7C3AED),
    'Culture': Color(0xFFDB2777),
    'Succès': Color(0xFF059669),
    'Patrimoine': Color(0xFFD97706),
    'Naissance': Color(0xFFE11D48),
    'Autre': Color(0xFF6B7280),
  };

  static Color colorFor(String? tag) => colors[tag] ?? colors['Autre']!;
}
