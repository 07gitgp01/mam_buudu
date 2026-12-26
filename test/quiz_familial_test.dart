import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:mam_buudu/models/date_partielle.dart';
import 'package:mam_buudu/models/personne.dart';
import 'package:mam_buudu/services/quiz_familial.dart';

Personne _p(String id, String prenom, {int? annee, String? lieu, String? sexe}) => Personne(
      id: id,
      prenoms: prenom,
      nomNaissance: 'Ouédraogo',
      sexe: sexe,
      dateNaissance: annee == null ? null : DatePartielle(annee: annee),
      lieuNaissance: lieu,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

void main() {
  test('moins de 4 personnes : pas de quiz', () {
    expect(QuizFamilial.generer([_p('1', 'A', annee: 1950), _p('2', 'B', annee: 1960)]), isEmpty);
  });

  test('chaque question a une bonne réponse parmi des choix sans doublon', () {
    final famille = [
      _p('1', 'Paul', annee: 1950, lieu: 'Koudougou', sexe: 'M'),
      _p('2', 'Awa', annee: 1955, lieu: 'Ouagadougou', sexe: 'F'),
      _p('3', 'Issa', annee: 1980, lieu: 'Bobo', sexe: 'M'),
      _p('4', 'Mariam', annee: 1985, lieu: 'Kaya', sexe: 'F'),
      _p('5', 'Ali', annee: 1985, sexe: 'M'),
    ];
    for (var seed = 0; seed < 20; seed++) {
      final qs = QuizFamilial.generer(famille, random: Random(seed));
      expect(qs.length, greaterThanOrEqualTo(QuizFamilial.minimumQuestions));
      expect(qs.length, lessThanOrEqualTo(QuizFamilial.maximumQuestions));
      for (final q in qs) {
        expect(q.options, contains(q.reponse));
        expect(q.options.toSet().length, q.options.length, reason: q.question);
      }
    }
  });

  test('petite famille : les années proches complètent les choix', () {
    final famille = [
      _p('1', 'Paul', annee: 1950),
      _p('2', 'Awa', annee: 1950),
      _p('3', 'Issa'),
      _p('4', 'Mariam'),
    ];
    final qs = QuizFamilial.generer(famille, random: Random(1));
    final annees = qs.where((q) => q.question.startsWith('En quelle année'));
    expect(annees, isNotEmpty);
    for (final q in annees) {
      expect(q.options.length, 4);
    }
  });

  test('points selon le temps restant', () {
    expect(QuizFamilial.points(15), 10);
    expect(QuizFamilial.points(1), 1);
  });
}
