import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../services/api_service.dart';
import '../theme/mb_theme.dart';
import '../widgets/landing/landing_sections.dart';

/// Écran de bienvenue avant connexion. Mêmes sections, mêmes textes et même
/// style que la page d'accueil du web (`src/app/landing`), adaptés au téléphone.
/// Le panneau « Application mobile, bientôt » du web n'y est pas repris.
class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final _defilement = ScrollController();
  bool _barrePleine = false;
  List<PlanTarif> _plans = const [];

  @override
  void initState() {
    super.initState();
    _defilement.addListener(_surDefilement);
    _chargerPlans();
  }

  @override
  void dispose() {
    _defilement.dispose();
    super.dispose();
  }

  void _surDefilement() {
    final pleine = _defilement.offset > 24;
    if (pleine != _barrePleine) setState(() => _barrePleine = pleine);
  }

  /// Comme sur le web : sans réponse de l'API, la section Tarifs est masquée.
  Future<void> _chargerPlans() async {
    try {
      final reponse = await ApiService.get('/api/subscription/plans');
      if (reponse.statusCode != 200) return;
      final plans = (jsonDecode(reponse.body) as List)
          .map((j) => PlanTarif.fromJson(j as Map<String, dynamic>))
          .toList();
      if (mounted) setState(() => _plans = plans);
    } catch (e) {
      debugPrint('Tarifs indisponibles : $e');
    }
  }

  void _creer() => Navigator.of(context).pushNamed('/register');
  void _seConnecter() => Navigator.of(context).pushNamed('/login');

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _barrePleine ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            SingleChildScrollView(
              controller: _defilement,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LandingHero(onCreer: _creer, onSeConnecter: _seConnecter),
                  const LandingReperes(),
                  const LandingPiliers(),
                  const LandingAcces(),
                  const LandingGalerie(),
                  if (_plans.isNotEmpty) LandingTarifs(plans: _plans, onChoisir: _creer),
                  const LandingFaq(),
                  LandingAppelFinal(onCreer: _creer, onSeConnecter: _seConnecter),
                ],
              ),
            ),
            _Barre(pleine: _barrePleine, onSeConnecter: _seConnecter),
          ],
        ),
      ),
    );
  }
}

/// Barre fixe : transparente sur le héros, blanche dès qu'on défile. La
/// connexion reste ainsi à portée de main sur toute la page.
class _Barre extends StatelessWidget {
  final bool pleine;
  final VoidCallback onSeConnecter;
  const _Barre({required this.pleine, required this.onSeConnecter});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final encre = pleine ? MBColors.textPrimary : Colors.white;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.fromLTRB(
        MBSpace.xl,
        MediaQuery.paddingOf(context).top + 8,
        MBSpace.lg,
        8,
      ),
      decoration: BoxDecoration(
        color: pleine ? Colors.white : Colors.white.withValues(alpha: 0),
        boxShadow: pleine ? MBShadow.md : null,
      ),
      child: Row(
        children: [
          SvgPicture.asset(
            pleine ? 'assets/images/logo.svg' : 'assets/images/logo_blanc.svg',
            width: 32,
            height: 32,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Mam Buudu',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MBText.h3.copyWith(color: encre),
            ),
          ),
          TextButton(
            onPressed: onSeConnecter,
            style: TextButton.styleFrom(
              foregroundColor: pleine ? c.primaryDark : Colors.white,
              backgroundColor: pleine ? c.primaryBg : Colors.white.withValues(alpha: 0.1),
              side: BorderSide(
                color: pleine ? c.primaryBorder : Colors.white.withValues(alpha: 0.3),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              minimumSize: const Size(48, 44),
            ),
            child: const Text('Se connecter'),
          ),
        ],
      ),
    );
  }
}
