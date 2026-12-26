import 'package:flutter_test/flutter_test.dart';
import 'package:mam_buudu/models/date_partielle.dart';

void main() {
  group('DatePartielle : format échangé avec l\'API et le web', () {
    test('toStorage produit YYYY, YYYY-MM ou YYYY-MM-DD', () {
      expect(DatePartielle(annee: 1950).toStorage(), '1950');
      expect(DatePartielle(annee: 1950, mois: 3).toStorage(), '1950-03');
      expect(DatePartielle(annee: 1950, mois: 3, jour: 7).toStorage(), '1950-03-07');
    });

    test('fromString relit les formats du web', () {
      expect(DatePartielle.fromString('1950'), DatePartielle(annee: 1950));
      expect(DatePartielle.fromString('1950-03'), DatePartielle(annee: 1950, mois: 3));
      expect(DatePartielle.fromString('1950-03-07'),
          DatePartielle(annee: 1950, mois: 3, jour: 7));
      expect(DatePartielle.fromString('1950-03-07T00:00:00.000Z'),
          DatePartielle(annee: 1950, mois: 3, jour: 7));
    });

    test('fromString relit les anciennes valeurs locales', () {
      expect(DatePartielle.fromString('1950-00-00'), DatePartielle(annee: 1950));
      expect(DatePartielle.fromString('1950-03-00'), DatePartielle(annee: 1950, mois: 3));
      expect(DatePartielle.fromString('7 mars 1950'),
          DatePartielle(annee: 1950, mois: 3, jour: 7));
      expect(DatePartielle.fromString('mars 1950'), DatePartielle(annee: 1950, mois: 3));
      expect(DatePartielle.fromString('7/3/1950'),
          DatePartielle(annee: 1950, mois: 3, jour: 7));
    });

    test('aller-retour sans perte', () {
      for (final d in [
        DatePartielle(annee: 1900),
        DatePartielle(annee: 1900, mois: 12),
        DatePartielle(annee: 1900, mois: 12, jour: 31),
      ]) {
        expect(DatePartielle.fromString(d.toStorage()), d);
      }
    });

    test('tryParse ne lève pas d\'exception', () {
      expect(DatePartielle.tryParse(null), isNull);
      expect(DatePartielle.tryParse(''), isNull);
      expect(DatePartielle.tryParse('n\'importe quoi'), isNull);
    });
  });
}
