import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mam_buudu/models/date_partielle.dart';
import 'package:mam_buudu/models/personne.dart';
import 'package:mam_buudu/models/union.dart';
import 'package:mam_buudu/services/arbre_ancetres.dart';
import 'package:mam_buudu/widgets/arbre_ancetres_vue.dart';
import 'package:mam_buudu/widgets/arbre_eventail_vue.dart';
import 'package:mam_buudu/widgets/arbre_liste_vue.dart';

Personne _p(String prenom, {String? sexe, int? annee}) => Personne(
  id: prenom,
  prenoms: prenom,
  nomNaissance: 'Sawadogo',
  sexe: sexe,
  dateNaissance: annee == null ? null : DatePartielle(annee: annee),
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  final personnes = {
    for (final p in [
      _p('Ousmane', sexe: 'M', annee: 1930),
      _p('Boukary', sexe: 'M', annee: 1960),
      _p('Fati'), // sexe non renseigné
      _p('Awa', sexe: 'F', annee: 1990),
    ])
      p.id: p,
  };
  final arbre = ArbreAncetres(
    personnes: personnes,
    unions: [
      Union(id: 'u1', parentIds: const ['Fati', 'Boukary'], enfantIds: const ['Awa']),
      Union(id: 'u2', parentIds: const ['Ousmane'], enfantIds: const ['Boukary']),
    ],
  );

  group('Ascendance', () {
    test('remonte les générations et signale les parents inconnus', () {
      final awa = arbre.construire('Awa')!;
      expect(awa.pere!.personne!.id, 'Boukary');
      expect(awa.pere!.pere!.personne!.id, 'Ousmane');
      expect(awa.pere!.mere!.personne, isNull);
      expect(awa.profondeur, 3);
    });

    test('un parent au sexe non renseigné prend la place libre', () {
      expect(arbre.construire('Awa')!.mere!.personne!.id, 'Fati');
    });

    test('respecte le nombre de générations demandé', () {
      expect(arbre.construire('Awa', generations: 1)!.profondeur, 1);
    });

    test("s'ouvre sur la personne dont l'ascendance remonte le plus loin", () {
      expect(arbre.departParDefaut(), 'Awa');
    });

    test('une boucle dans les données ne bloque pas', () {
      final boucle = ArbreAncetres(
        personnes: personnes,
        unions: [
          Union(id: 'a', parentIds: const ['Awa'], enfantIds: const ['Fati']),
          Union(id: 'b', parentIds: const ['Fati'], enfantIds: const ['Awa']),
        ],
      );
      expect(boucle.departParDefaut(), isNotNull);
      expect(boucle.construire('Awa'), isNotNull);
    });
  });

  test('Éventail : le père à gauche, à droite en vue renversée', () {
    final awa = arbre.construire('Awa')!;
    double milieu(bool renverse) {
      final part = partsEventail(
        awa,
        renverse: renverse,
      ).firstWhere((p) => p.noeud.personne?.id == 'Boukary');
      return cos((part.debut + part.fin) / 2);
    }

    expect(milieu(false), lessThan(0));
    expect(milieu(true), greaterThan(0));
  });

  test('Liste : tri par naissance, dates inconnues à la fin, et recherche', () {
    ids(List<Personne> l) => l.map((p) => p.id).toList();
    expect(ids(trierListe(personnes.values, tri: TriListe.naissance)), [
      'Ousmane',
      'Boukary',
      'Awa',
      'Fati',
    ]);
    expect(ids(trierListe(personnes.values, tri: TriListe.naissance, croissant: false)), [
      'Awa',
      'Boukary',
      'Ousmane',
      'Fati',
    ]);
    expect(ids(trierListe(personnes.values, recherche: 'BOU')), ['Boukary']);
  });

  group('Appui sur une personne', () {
    for (final renverse in [false, true]) {
      testWidgets('Ancêtres (renversé : $renverse)', (tester) async {
        Personne? ouvert;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ArbreAncetresVue(
                racine: arbre.construire('Awa')!,
                renverse: renverse,
                onTap: (p) => ouvert = p,
              ),
            ),
          ),
        );
        await tester.tap(find.text('Awa Sawadogo'));
        expect(ouvert?.id, 'Awa');
        expect(find.text('Père inconnu'), findsWidgets);
      });

      testWidgets('Éventail (renversé : $renverse)', (tester) async {
        Personne? ouvert;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ArbreEventailVue(
                racine: arbre.construire('Awa', generations: 1)!,
                renverse: renverse,
                onTap: (p) => ouvert = p,
              ),
            ),
          ),
        );
        final dessin = tester.getRect(
          find.descendant(of: find.byType(ArbreEventailVue), matching: find.byType(FittedBox)),
        );
        // Une seule génération : le père occupe la moitié gauche.
        await tester.tapAt(
          Offset(
            dessin.left + dessin.width * (renverse ? 0.78 : 0.22),
            dessin.top + dessin.height * 0.38,
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(ouvert?.id, 'Boukary');
      });
    }
  });
}
