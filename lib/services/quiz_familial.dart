import 'dart:math';
import '../models/personne.dart';

/// Une question du quiz familial.
class QuizQuestion {
  final String question;
  final List<String> options;
  final String reponse;
  final String? explication;

  const QuizQuestion({
    required this.question,
    required this.options,
    required this.reponse,
    this.explication,
  });
}

/// Génère le quiz à partir des vraies personnes de l'arbre, avec les mêmes
/// types de questions que le web (année de naissance, qui est né en…, lieu
/// de naissance, homme ou femme).
///
/// Par rapport au web, les mauvaises réponses n'ont jamais de doublon, et
/// les années proches complètent les choix quand la famille est petite.
class QuizFamilial {
  QuizFamilial._();

  /// En dessous, on ne lance pas le quiz.
  static const minimumQuestions = 4;
  static const maximumQuestions = 10;

  /// Secondes par question.
  static const dureeQuestion = 15;

  /// Points maximum par question (réponse immédiate).
  static const pointsMax = 10;

  /// Points gagnés pour une bonne réponse, selon le temps restant.
  static int points(int secondesRestantes) =>
      (secondesRestantes / dureeQuestion * pointsMax).ceil().clamp(1, pointsMax);

  static List<QuizQuestion> generer(List<Personne> toutes, {Random? random}) {
    final rnd = random ?? Random();
    List<T> melange<T>(Iterable<T> l) => l.toList()..shuffle(rnd);

    final ps = toutes
        .where((p) => (p.prenoms ?? '').trim().isNotEmpty || (p.nomNaissance ?? p.nomUsage ?? '').trim().isNotEmpty)
        .toList();
    if (ps.length < 4) return [];
    final questions = <QuizQuestion>[];

    // Années de naissance connues.
    final avecAnnee = ps.where((p) => p.dateNaissance != null).toList();

    // 1. En quelle année est né(e) X ?
    for (final p in melange(avecAnnee).take(4)) {
      final annee = p.dateNaissance!.annee;
      final autres = melange(
        avecAnnee.map((x) => x.dateNaissance!.annee).where((a) => a != annee).toSet(),
      ).take(3).toList();
      // Compléter avec des années proches si la famille est petite.
      var ecart = 1;
      while (autres.length < 3 && ecart < 40) {
        for (final a in [annee - ecart * 3, annee + ecart * 3]) {
          if (autres.length < 3 && a != annee && !autres.contains(a) && a <= DateTime.now().year) {
            autres.add(a);
          }
        }
        ecart++;
      }
      questions.add(QuizQuestion(
        question: 'En quelle année est ${_ne(p)} ${_nom(p)} ?',
        reponse: '$annee',
        options: melange(['$annee', ...autres.map((a) => '$a')]),
        explication: '${_nom(p)} est ${_ne(p)} en $annee.',
      ));
    }

    // 2. Qui est né(e) en [année] ?
    for (final p in melange(avecAnnee).take(4)) {
      final annee = p.dateNaissance!.annee;
      final nom = _nom(p);
      final faux = melange(
        ps
            .where((x) => x.id != p.id && x.dateNaissance?.annee != annee)
            .map(_nom)
            .where((n) => n != nom)
            .toSet(),
      ).take(3).toList();
      if (faux.length < 3) continue;
      questions.add(QuizQuestion(
        question: 'Qui est ${_ne(p)} en $annee ?',
        reponse: nom,
        options: melange([nom, ...faux]),
        explication: '$nom est ${_ne(p)} en $annee.',
      ));
    }

    // 3. Où est né(e) X ?
    final avecLieu = ps.where((p) => (p.lieuNaissance ?? '').trim().isNotEmpty).toList();
    for (final p in melange(avecLieu).take(3)) {
      final lieu = p.lieuNaissance!.trim();
      final faux = melange(
        avecLieu.map((x) => x.lieuNaissance!.trim()).where((l) => l != lieu).toSet(),
      ).take(3).toList();
      if (faux.length < 3) continue;
      questions.add(QuizQuestion(
        question: 'Où est ${_ne(p)} ${_nom(p)} ?',
        reponse: lieu,
        options: melange([lieu, ...faux]),
        explication: '${_nom(p)} est ${_ne(p)} à $lieu.',
      ));
    }

    // 4. Homme ou femme ?
    for (final p in melange(ps.where((p) => p.sexe == 'M' || p.sexe == 'F')).take(3)) {
      final homme = p.sexe == 'M';
      questions.add(QuizQuestion(
        question: '${_nom(p)} est…',
        reponse: homme ? 'Un homme' : 'Une femme',
        options: const ['Un homme', 'Une femme'],
        explication: '${_nom(p)} est ${homme ? 'un homme' : 'une femme'}.',
      ));
    }

    return melange(questions).take(maximumQuestions).toList();
  }

  static String _nom(Personne p) => p.nomComplet.trim();

  static String _ne(Personne p) => p.sexe == 'F' ? 'née' : 'né';
}
