import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/activity_log.dart';
import 'api_service.dart';

/// Journal d'activité familiale, consommant GET /api/activity (mam_buudu-api).
class ActivityService {
  Future<ActivityPage> getActivity({int page = 1, int limit = 30}) async {
    try {
      final response = await ApiService.get('/api/activity?page=$page&limit=$limit');
      if (response.statusCode != 200) {
        return const ActivityPage(entries: [], page: 1, totalPages: 1, erreur: true);
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final data = body['data'] as List? ?? [];
      return ActivityPage(
        entries: data.map((j) => ActivityLogEntry.fromApiJson(j as Map<String, dynamic>)).toList(),
        page: body['page'] as int? ?? 1,
        totalPages: body['totalPages'] as int? ?? 1,
      );
    } catch (e) {
      debugPrint('Erreur lors du chargement de l\'historique: $e');
      return const ActivityPage(entries: [], page: 1, totalPages: 1, erreur: true);
    }
  }
}
