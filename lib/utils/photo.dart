import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';

/// Une photo de personne est soit une URL (photo envoyée au serveur, y compris
/// depuis le web), soit un fichier local (photo choisie, pas encore envoyée).
bool estPhotoDistante(String? path) =>
    path != null && (path.startsWith('http://') || path.startsWith('https://'));

/// Renvoie l'image à afficher, ou null s'il n'y a pas de photo exploitable.
ImageProvider? photoProvider(String? path) {
  if (path == null || path.isEmpty) return null;
  if (estPhotoDistante(path)) return CachedNetworkImageProvider(path);
  final file = File(path);
  return file.existsSync() ? FileImage(file) : null;
}
