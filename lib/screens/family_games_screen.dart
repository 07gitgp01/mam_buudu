import 'dart:async';
import 'package:flutter/material.dart';
import '../database/personne_repository.dart';
import '../models/personne.dart';
import '../services/quiz_familial.dart';
import '../theme/mb_theme.dart';
import '../widgets/mb/mb_components.dart';

/// Jeux familiaux, comme sur le web : le Quiz familial se joue avec les
/// vraies personnes de l'arbre, les autres jeux sont annoncés « Bientôt ».
class FamilyGamesScreen extends StatefulWidget {
  const FamilyGamesScreen({super.key});

  @override
  State<FamilyGamesScreen> createState() => _FamilyGamesScreenState();
}

enum _Etat { menu, partie, resultat }

class _Jeu {
  final String titre;
  final String description;
  final IconData icon;
  final Color couleur;
  final int points;
  final String difficulte;

  const _Jeu(this.titre, this.description, this.icon, this.couleur, this.points, this.difficulte);
}

/// Mêmes jeux que le web, dans le même ordre.
const _bientot = [
  _Jeu('Mémoire', 'Retrouvez les paires de membres de la famille.', Icons.grid_view_rounded,
      MBColors.pink, 30, 'Facile'),
  _Jeu('Qui est qui ?', 'Devinez quel membre de la famille est sur la photo.',
      Icons.person_search_rounded, Color(0xFF6366F1), 40, 'Moyen'),
  _Jeu('Timeline Challenge', 'Remettez les événements dans l\'ordre chronologique.',
      Icons.timeline_rounded, MBColors.success, 60, 'Difficile'),
  _Jeu('Arbre Express', 'Reconstituez l\'arbre généalogique le plus vite possible.',
      Icons.account_tree_rounded, MBColors.terre, 70, 'Difficile'),
  _Jeu('Tournoi Famille', 'Affrontez les membres de votre famille en temps réel.',
      Icons.emoji_events_rounded, MBColors.warning, 100, 'Moyen'),
];

class _FamilyGamesScreenState extends State<FamilyGamesScreen> {
  bool _chargement = true;
  List<Personne> _personnes = [];
  bool _quizPossible = false;

  _Etat _etat = _Etat.menu;
  List<QuizQuestion> _questions = [];
  int _index = 0;
  String? _choix; // '' = temps écoulé
  int _score = 0;
  int _bonnes = 0;
  int _temps = QuizFamilial.dureeQuestion;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _charger() async {
    List<Personne> personnes = [];
    try {
      personnes = await PersonneRepository().getAll();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _personnes = personnes;
      _quizPossible = QuizFamilial.generer(personnes).length >= QuizFamilial.minimumQuestions;
      _chargement = false;
    });
  }

  bool get _repondu => _choix != null;
  QuizQuestion get _question => _questions[_index];

  void _lancer() {
    final questions = QuizFamilial.generer(_personnes);
    if (questions.length < QuizFamilial.minimumQuestions) return;
    setState(() {
      _questions = questions;
      _index = 0;
      _score = 0;
      _bonnes = 0;
      _choix = null;
      _etat = _Etat.partie;
    });
    _demarrerChrono();
  }

  void _demarrerChrono() {
    _timer?.cancel();
    _temps = QuizFamilial.dureeQuestion;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        _temps--;
        if (_temps <= 0) {
          t.cancel();
          _choix ??= '';
        }
      });
    });
  }

  void _repondre(String option) {
    if (_repondu) return;
    _timer?.cancel();
    setState(() {
      _choix = option;
      if (option == _question.reponse) {
        _bonnes++;
        _score += QuizFamilial.points(_temps);
      }
    });
  }

  void _suivante() {
    if (_index < _questions.length - 1) {
      setState(() {
        _index++;
        _choix = null;
      });
      _demarrerChrono();
    } else {
      _timer?.cancel();
      setState(() => _etat = _Etat.resultat);
    }
  }

  void _retourMenu() {
    _timer?.cancel();
    setState(() => _etat = _Etat.menu);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return PopScope(
      // Pendant une partie, « retour » ramène à la liste des jeux.
      canPop: _etat == _Etat.menu,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _retourMenu();
      },
      child: Scaffold(
        backgroundColor: c.bgApp,
        appBar: AppBar(
          title: Text(_etat == _Etat.menu ? 'Jeux familiaux' : 'Quiz familial'),
          actions: [
            if (_etat == _Etat.partie)
              Padding(
                padding: const EdgeInsets.only(right: MBSpace.page),
                child: Center(
                  child: MBPill(label: '$_score pts', icon: Icons.stars_rounded, color: c.primaryDark),
                ),
              ),
          ],
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: switch (_etat) {
            _Etat.menu => _menu(c),
            _Etat.partie => _partie(c),
            _Etat.resultat => _resultat(c),
          },
        ),
      ),
    );
  }

  // ─── Menu ───────────────────────────────────────────────────────────

  Widget _menu(MBThemeColors c) {
    return ListView(
      key: const ValueKey('menu'),
      padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, MBSpace.xxl),
      children: [
        Text(
          'Apprenez l\'histoire de votre famille en vous amusant.',
          style: MBText.body.copyWith(color: MBColors.textSecondary),
        ),
        const SizedBox(height: MBSpace.lg),
        if (_chargement)
          const MBSkeleton(height: 230)
        else
          _carteQuiz(c),
        const SizedBox(height: MBSpace.xl),
        const MBSectionHeader(title: 'Bientôt'),
        const SizedBox(height: MBSpace.sm),
        for (final j in _bientot) ...[
          _carteBientot(j),
          const SizedBox(height: MBSpace.sm),
        ],
      ],
    );
  }

  Widget _carteQuiz(MBThemeColors c) {
    return Container(
      padding: const EdgeInsets.all(MBSpace.xl),
      decoration: BoxDecoration(
        color: c.night,
        borderRadius: BorderRadius.circular(MBRadius.hero),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(MBRadius.card),
                ),
                child: const Icon(Icons.quiz_rounded, color: Colors.white, size: 28),
              ),
              const Spacer(),
              const MBPill(
                label: 'Moyen',
                color: MBColors.warning,
                background: MBColors.warningBg,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: MBSpace.lg),
          Text('Quiz familial', style: MBText.h2.copyWith(color: Colors.white)),
          const SizedBox(height: MBSpace.xs),
          Text(
            'Testez vos connaissances sur votre famille : naissances, lieux, prénoms.',
            style: MBText.body.copyWith(color: Colors.white.withValues(alpha: 0.75)),
          ),
          const SizedBox(height: MBSpace.lg),
          Wrap(
            spacing: MBSpace.lg,
            runSpacing: MBSpace.xs,
            children: [
              _info(Icons.help_outline_rounded, 'Jusqu\'à ${QuizFamilial.maximumQuestions} questions'),
              _info(Icons.timer_outlined, '${QuizFamilial.dureeQuestion} s par question'),
            ],
          ),
          const SizedBox(height: MBSpace.lg),
          if (_quizPossible)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _lancer,
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: c.night),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Jouer'),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(MBSpace.md),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(MBRadius.lg),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: MBSpace.sm),
                  Expanded(
                    child: Text(
                      'Ajoutez au moins 4 membres, avec leur année de naissance, pour jouer.',
                      style: MBText.bodySmall.copyWith(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String texte) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.white.withValues(alpha: 0.7)),
          const SizedBox(width: MBSpace.xs),
          Text(texte, style: MBText.bodySmall.copyWith(color: Colors.white.withValues(alpha: 0.85))),
        ],
      );

  Widget _carteBientot(_Jeu j) {
    final (couleur, fond) = switch (j.difficulte) {
      'Facile' => (MBColors.success, MBColors.successBg),
      'Difficile' => (MBColors.error, MBColors.errorBg),
      _ => (MBColors.warning, MBColors.warningBg),
    };
    return MBCard(
      padding: const EdgeInsets.all(MBSpace.md),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: j.couleur.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(MBRadius.lg),
                ),
                child: Icon(j.icon, color: j.couleur),
              ),
              Positioned(
                right: -4,
                bottom: -4,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.lock_rounded, size: 12, color: MBColors.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(width: MBSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(j.titre, style: MBText.title),
                const SizedBox(height: 2),
                Text(j.description,
                    style: MBText.bodySmall.copyWith(color: MBColors.textSecondary),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: MBSpace.xs),
                Row(
                  children: [
                    MBPill(label: j.difficulte, color: couleur, background: fond, dense: true),
                    const SizedBox(width: MBSpace.sm),
                    const Icon(Icons.stars_rounded, size: 14, color: MBColors.warning),
                    const SizedBox(width: 2),
                    Text('${j.points} pts',
                        style: MBText.bodySmall.copyWith(color: MBColors.textSecondary)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Partie ─────────────────────────────────────────────────────────

  Widget _partie(MBThemeColors c) {
    final q = _question;
    final tempsEcoule = _choix == '';
    final urgent = _temps <= 5 && !_repondu;
    return ListView(
      key: ValueKey('q$_index'),
      padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, MBSpace.xxl),
      children: [
        Row(
          children: [
            Text('Question ${_index + 1} sur ${_questions.length}',
                style: MBText.label.copyWith(color: MBColors.textSecondary)),
            const Spacer(),
            Text('$_bonnes bonne${_bonnes > 1 ? 's' : ''} réponse${_bonnes > 1 ? 's' : ''}',
                style: MBText.label.copyWith(color: MBColors.textSecondary)),
          ],
        ),
        const SizedBox(height: MBSpace.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(MBRadius.full),
          child: LinearProgressIndicator(
            value: (_index + (_repondu ? 1 : 0)) / _questions.length,
            minHeight: 6,
            backgroundColor: MBColors.border,
            color: c.primary,
          ),
        ),
        const SizedBox(height: MBSpace.xl),
        MBCard(
          padding: const EdgeInsets.all(MBSpace.xl),
          child: Column(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: _temps / QuizFamilial.dureeQuestion,
                      strokeWidth: 5,
                      backgroundColor: MBColors.borderLight,
                      color: urgent ? MBColors.error : c.primary,
                      strokeCap: StrokeCap.round,
                    ),
                    Center(
                      child: Text('$_temps',
                          style: MBText.h2.copyWith(color: urgent ? MBColors.error : c.primaryDark)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: MBSpace.lg),
              Text(q.question, style: MBText.h3, textAlign: TextAlign.center),
            ],
          ),
        ),
        const SizedBox(height: MBSpace.lg),
        for (var i = 0; i < q.options.length; i++) ...[
          _option(c, q, i),
          const SizedBox(height: MBSpace.sm),
        ],
        if (_repondu) ...[
          const SizedBox(height: MBSpace.sm),
          if (tempsEcoule)
            _bandeau(Icons.timer_off_rounded, 'Temps écoulé !', MBColors.error, MBColors.errorBg)
          else if (_choix == q.reponse)
            _bandeau(Icons.celebration_rounded, 'Bonne réponse ! ${q.explication ?? ''}',
                MBColors.success, MBColors.successBg)
          else if (q.explication != null)
            _bandeau(Icons.info_outline_rounded, q.explication!, c.primaryDark, MBColors.surface),
          if (tempsEcoule && q.explication != null) ...[
            const SizedBox(height: MBSpace.sm),
            _bandeau(Icons.info_outline_rounded, q.explication!, c.primaryDark, MBColors.surface),
          ],
          const SizedBox(height: MBSpace.lg),
          FilledButton.icon(
            onPressed: _suivante,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text(_index < _questions.length - 1 ? 'Question suivante' : 'Voir le résultat'),
          ),
        ],
      ],
    );
  }

  Widget _option(MBThemeColors c, QuizQuestion q, int i) {
    final opt = q.options[i];
    final bonne = opt == q.reponse;
    final choisie = opt == _choix;
    Color fond = MBColors.surface;
    Color bord = MBColors.border;
    Color texte = MBColors.textPrimary;
    Color lettreFond = c.primaryBg;
    Color lettre = c.primaryDark;
    IconData? icone;
    if (_repondu) {
      if (bonne) {
        fond = MBColors.successBg;
        bord = MBColors.success;
        lettreFond = MBColors.success;
        lettre = Colors.white;
        icone = Icons.check_circle_rounded;
      } else if (choisie) {
        fond = MBColors.errorBg;
        bord = MBColors.error;
        lettreFond = MBColors.error;
        lettre = Colors.white;
        icone = Icons.cancel_rounded;
      } else {
        texte = MBColors.textMuted;
        lettreFond = MBColors.bgNeutral;
        lettre = MBColors.textMuted;
      }
    }
    return Material(
      color: fond,
      borderRadius: BorderRadius.circular(MBRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(MBRadius.card),
        onTap: _repondu ? null : () => _repondre(opt),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: MBSpace.md, vertical: MBSpace.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MBRadius.card),
            border: Border.all(color: bord, width: _repondu && (bonne || choisie) ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: lettreFond, borderRadius: BorderRadius.circular(MBRadius.md)),
                child: Text('ABCD'[i], style: MBText.label.copyWith(color: lettre)),
              ),
              const SizedBox(width: MBSpace.md),
              Expanded(child: Text(opt, style: MBText.title.copyWith(color: texte))),
              if (icone != null) Icon(icone, color: bonne ? MBColors.success : MBColors.error),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bandeau(IconData icon, String texte, Color couleur, Color fond) => Container(
        padding: const EdgeInsets.all(MBSpace.md),
        decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(MBRadius.lg)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: couleur, size: 20),
            const SizedBox(width: MBSpace.sm),
            Expanded(child: Text(texte.trim(), style: MBText.body.copyWith(color: couleur))),
          ],
        ),
      );

  // ─── Résultat ───────────────────────────────────────────────────────

  Widget _resultat(MBThemeColors c) {
    final max = _questions.length * QuizFamilial.pointsMax;
    final pct = max == 0 ? 0 : (_score * 100 / max).round();
    final (titre, couleur, fond) = pct >= 80
        ? ('Excellent !', MBColors.warning, MBColors.warningBg)
        : pct >= 60
            ? ('Bien joué !', c.primary, c.primaryBg)
            : pct >= 40
                ? ('Pas mal !', MBColors.terre, MBColors.terreSoft)
                : ('Continuez à explorer !', MBColors.textSecondary, MBColors.bgNeutral);
    return ListView(
      key: const ValueKey('resultat'),
      padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.xl, MBSpace.page, MBSpace.xxl),
      children: [
        MBCard(
          padding: const EdgeInsets.all(MBSpace.xl),
          child: Column(
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(color: fond, shape: BoxShape.circle),
                child: Icon(Icons.emoji_events_rounded, size: 48, color: couleur),
              ),
              const SizedBox(height: MBSpace.lg),
              Text(titre, style: MBText.h2, textAlign: TextAlign.center),
              const SizedBox(height: MBSpace.sm),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: '$_score', style: MBText.display.copyWith(color: c.primaryDark)),
                  TextSpan(
                      text: ' / $max pts',
                      style: MBText.body.copyWith(color: MBColors.textSecondary)),
                ]),
              ),
              const SizedBox(height: MBSpace.lg),
              Row(
                children: [
                  Expanded(
                    child: MBStatTile(
                      icon: Icons.check_circle_rounded,
                      value: '$_bonnes / ${_questions.length}',
                      label: 'Bonnes réponses',
                    ),
                  ),
                  const SizedBox(width: MBSpace.sm),
                  Expanded(
                    child: MBStatTile(
                      icon: Icons.percent_rounded,
                      value: '$pct %',
                      label: 'Score',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: MBSpace.xl),
        FilledButton.icon(
          onPressed: _lancer,
          icon: const Icon(Icons.replay_rounded),
          label: const Text('Rejouer'),
        ),
        const SizedBox(height: MBSpace.sm),
        OutlinedButton.icon(
          onPressed: _retourMenu,
          icon: const Icon(Icons.arrow_back_rounded),
          label: const Text('Retour aux jeux'),
        ),
      ],
    );
  }
}
