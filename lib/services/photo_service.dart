import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/photo.dart';
import 'api_service.dart';

/// Service pour la galerie photo familiale (album par personne + galerie
/// globale), consommant /api/photos (mam_buudu-api).
class PhotoService {
  /// Galerie paginée de toute la famille (toutes personnes confondues).
  Future<GaleriePage> getGalerie({int page = 1, int limit = 24}) async {
    try {
      final response = await ApiService.get('/api/photos?page=$page&limit=$limit');
      if (response.statusCode != 200) {
        return const GaleriePage(photos: [], page: 1, totalPages: 1, total: 0);
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final data = body['data'] as List? ?? [];
      return GaleriePage(
        photos: data.map((j) => Photo.fromApiJson(j as Map<String, dynamic>)).toList(),
        page: body['page'] as int? ?? 1,
        totalPages: body['totalPages'] as int? ?? 1,
        total: body['total'] as int? ?? 0,
      );
    } catch (e) {
      debugPrint('Erreur lors du chargement de la galerie: $e');
      return const GaleriePage(photos: [], page: 1, totalPages: 1, total: 0);
    }
  }

  /// Album photo d'une personne précise.
  Future<List<Photo>> getAlbum(String personneId) async {
    try {
      final response = await ApiService.get('/api/photos/$personneId');
      if (response.statusCode != 200) return [];
      final list = jsonDecode(response.body) as List<dynamic>;
      return list.map((j) => Photo.fromApiJson(j as Map<String, dynamic>)).toList();
    } catch (e) {
      debugPrint('Erreur lors du chargement de l\'album: $e');
      return [];
    }
  }

  Future<Photo?> addPhoto({
    required String personneId,
    required File file,
    String? caption,
    String? datePrise,
    String? lieuPrise,
    List<String>? notifyUserIds,
  }) async {
    final json = await ApiService.uploadAlbumPhoto(
      personneId,
      file,
      caption: caption,
      datePrise: datePrise,
      lieuPrise: lieuPrise,
      notifyUserIds: notifyUserIds,
    );
    if (json == null) return null;
    return Photo.fromApiJson(json);
  }

  Future<Photo?> updatePhoto(String photoId, {String? caption, String? datePrise, String? lieuPrise}) async {
    try {
      final response = await ApiService.patch('/api/photos/$photoId', {
        if (caption != null) 'caption': caption,
        if (datePrise != null) 'datePrise': datePrise,
        if (lieuPrise != null) 'lieuPrise': lieuPrise,
      });
      if (response.statusCode != 200) return null;
      return Photo.fromApiJson(jsonDecode(response.body) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Erreur lors de la mise à jour de la photo: $e');
      return null;
    }
  }

  Future<bool> deletePhoto(String photoId) async {
    try {
      final response = await ApiService.delete('/api/photos/$photoId');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Erreur lors de la suppression de la photo: $e');
      return false;
    }
  }
}
