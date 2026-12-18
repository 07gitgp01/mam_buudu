import 'package:flutter_test/flutter_test.dart';
import 'package:mam_buudu/models/date_partielle.dart';

void main() {
  group('DatePartielle.fromString', () {
    test('date complète en français', () {
      final d = DatePartielle.fromString('7 janvier 1999');
      expect(d.annee, 1999);
      expect(d.mois, 1);
      expect(d.jour, 7);
    });

    test('mois et année', () {
      final d = DatePartielle.fromString('août 1960');
      expect(d.annee, 1960);
      expect(d.mois, 8);
      expect(d.jour, isNull);
    });

    test('date vide refusée', () {
      expect(() => DatePartielle.fromString(''), throwsArgumentError);
    });

    test('mois inconnu refusé', () {
      expect(() => DatePartielle.fromString('7 brumaire 1999'), throwsArgumentError);
    });
  });
}
