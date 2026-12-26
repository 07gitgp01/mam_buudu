import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';

/// Export du livret de famille. Les erreurs remontent à l'écran, qui les
/// affiche à l'utilisateur.
class LivretExportService {
  /// Partage le livret sous forme de page web (fichier .html).
  static Future<void> exporterHtml(String htmlContent, {String? nomFichier}) async {
    final directory = await getApplicationDocumentsDirectory();
    final fileName = nomFichier ?? 'livret_famille_${DateTime.now().millisecondsSinceEpoch}.html';
    final file = File('${directory.path}/$fileName');
    await file.writeAsString(htmlContent);
    await Share.shareXFiles([XFile(file.path)], text: 'Livret de famille');
    debugPrint('✅ HTML exporté: ${file.path}');
  }

  /// Convertit le livret HTML en PDF (moteur du téléphone) puis ouvre
  /// l'écran d'impression, d'où on peut aussi l'enregistrer ou le partager.
  static Future<void> exporterPdf(String htmlContent, {String? nomFichier}) async {
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) => Printing.convertHtml(format: format, html: htmlContent),
      name: nomFichier ?? 'Livret de famille',
      format: PdfPageFormat.a4,
    );
  }
}
