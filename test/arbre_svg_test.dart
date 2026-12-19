import 'package:flutter_test/flutter_test.dart';
import 'package:mam_buudu/models/date_partielle.dart';
import 'package:mam_buudu/models/personne.dart';
import 'package:mam_buudu/models/union.dart';
import 'package:mam_buudu/services/arbre_svg.dart';
import 'package:mam_buudu/services/html_generator.dart';

Personne _p(String id, String prenom, {int? annee, String sexe = 'M'}) => Personne(
      id: id,
      prenoms: prenom,
      nomNaissance: 'Sawadogo',
      sexe: sexe,
      dateNaissance: annee == null ? null : DatePartielle(annee: annee),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

void main() {
  final ousmane = _p('o', 'Ousmane', annee: 1951);
  final fatou = _p('f', 'Fatoumata', annee: 1955, sexe: 'F');
  final issa = _p('i', 'Issa', annee: 1980);
  final awa = _p('a', 'Awa <& Co>', annee: 1984, sexe: 'F');
  final malik = _p('m', 'Malik', annee: 2010);
  final personnes = [ousmane, fatou, issa, awa, malik];
  final u1 = Union(id: 'u1', type: 'mariage', parentIds: const ['o', 'f'], enfantIds: const ['i', 'a']);
  final u2 = Union(id: 'u2', type: 'mariage', parentIds: const ['i'], enfantIds: const ['m']);
  final unions = {'o': [u1], 'f': [u1], 'i': [u2]};
  final enfants = {'o': [issa, awa], 'f': [issa, awa], 'i': [malik]};

  test('dessine toute la descendance, sans doublon, texte échappé', () {
    final r = ArbreSvg.generer(
      racine: ousmane,
      toutesPersonnes: personnes,
      unionsParPersonne: unions,
      enfantsParPersonne: enfants,
    )!;
    expect(r.personnes, 4);
    expect(r.generations, 3);
    expect(r.sections.single.svg, startsWith('<svg'));
    expect(r.sections.single.svg, contains('∞ Fatoumata'));
    expect(r.sections.single.svg, contains('Awa &lt;&amp; Co&gt;'));
    expect(r.sections.single.svg, isNot(contains('<& Co>')));
  });

  test('pas de page arbre sans descendant', () {
    expect(
      ArbreSvg.generer(racine: malik, toutesPersonnes: personnes, unionsParPersonne: unions, enfantsParPersonne: enfants),
      isNull,
    );
  });

  test('le livret contient la page et son entrée au sommaire', () {
    final html = HtmlGenerator.genererLivret(
      racine: ousmane,
      toutesPersonnes: personnes,
      unionsParPersonne: unions,
      enfantsParPersonne: enfants,
    );
    expect(html, contains('href="#arbre"'));
    expect(html, contains('id="arbre"'));
    expect(html, contains('<svg'));

  });
}
