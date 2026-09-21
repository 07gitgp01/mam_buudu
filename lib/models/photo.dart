/// Photo d'album (galerie familiale), miroir de la table Photo de l'API
/// (mam_buudu-api/src/routes/photos.ts).
class Photo {
  final String id;
  final String url;
  final String? caption;
  final String? datePrise;
  final String? lieuPrise;
  final DateTime createdAt;
  final String personneId;
  final String? personneNom;

  const Photo({
    required this.id,
    required this.url,
    this.caption,
    this.datePrise,
    this.lieuPrise,
    required this.createdAt,
    required this.personneId,
    this.personneNom,
  });

  factory Photo.fromApiJson(Map<String, dynamic> json) {
    return Photo(
      id: json['id'] as String,
      url: json['url'] as String,
      caption: json['caption'] as String?,
      datePrise: json['datePrise'] as String?,
      lieuPrise: json['lieuPrise'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      personneId: json['personneId'] as String,
      personneNom: json['personneNom'] as String?,
    );
  }

  Photo copyWith({String? caption, String? datePrise, String? lieuPrise}) {
    return Photo(
      id: id,
      url: url,
      caption: caption ?? this.caption,
      datePrise: datePrise ?? this.datePrise,
      lieuPrise: lieuPrise ?? this.lieuPrise,
      createdAt: createdAt,
      personneId: personneId,
      personneNom: personneNom,
    );
  }
}

/// Résultat paginé de GET /api/photos
class GaleriePage {
  final List<Photo> photos;
  final int page;
  final int totalPages;
  final int total;

  const GaleriePage({
    required this.photos,
    required this.page,
    required this.totalPages,
    required this.total,
  });

  bool get hasMore => page < totalPages;
}
