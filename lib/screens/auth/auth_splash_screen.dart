import 'package:flutter/material.dart';
import '../../theme/mb_theme.dart';
import '../../widgets/mb/mb_components.dart';
import '../../services/api_service.dart';
import '../../services/biometric_service.dart';
import '../landing_screen.dart';

class AuthSplashScreen extends StatefulWidget {
  const AuthSplashScreen({super.key});

  @override
  State<AuthSplashScreen> createState() => _AuthSplashScreenState();
}

class _AuthSplashScreenState extends State<AuthSplashScreen> with TickerProviderStateMixin {
  late AnimationController _logoController;
  late AnimationController _textController;
  late Animation<double> _logoScale;
  late Animation<double> _textOpacity;

  String _statusText = 'Vérification de votre session...';

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _textController = AnimationController(duration: const Duration(milliseconds: 800), vsync: this);
    _logoScale = Tween<double>(
      begin: 0.5,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _logoController, curve: Curves.elasticOut));
    _textOpacity = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _textController, curve: Curves.easeIn));

    _logoController.forward();
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) _textController.forward();
    });

    _checkAndNavigate();
  }

  Future<void> _checkAndNavigate() async {
    // Attendre la fin des animations
    await Future.delayed(const Duration(milliseconds: 1800));
    if (!mounted) return;

    // 1. Session encore valide ?
    final sessionValid = await ApiService.isSessionValid();

    if (!sessionValid) {
      // Token absent ou expiré → login obligatoire
      _goToLanding();
      return;
    }

    // 2. Profil non complété → demander la question secrète
    final profileComplete = await ApiService.hasCompletedProfile();
    if (!profileComplete) {
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/complete_profile', (_) => false);
      }
      return;
    }

    // 3. Session valide : biométrie activée sur cet appareil ?
    final biometricEnabled = await BiometricService.isEnabled();

    if (!biometricEnabled) {
      // Pas de biométrie configurée → accès direct
      _goHome();
      return;
    }

    // 3. Biométrie activée → demander l'empreinte
    if (mounted) {
      setState(() => _statusText = 'Posez votre doigt pour déverrouiller');
    }

    final authenticated = await BiometricService.authenticate(
      reason: 'Déverrouillez Mam Buudu avec votre empreinte digitale',
    );

    if (!mounted) return;

    if (authenticated) {
      _goHome();
    } else {
      // Échec biométrie → on propose le login classique
      setState(() => _statusText = 'Authentification échouée');
      await Future.delayed(const Duration(milliseconds: 800));
      if (mounted) _goToLanding();
    }
  }

  void _goHome() {
    Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
  }

  void _goToLanding() {
    Navigator.of(
      context,
    ).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LandingScreen()), (_) => false);
  }

  @override
  void dispose() {
    _logoController.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedBuilder(
                animation: _logoScale,
                builder: (_, child) => Transform.scale(scale: _logoScale.value, child: child),
                child: const MBLogo(size: 112),
              ),
              const SizedBox(height: MBSpace.xl),
              AnimatedBuilder(
                animation: _textOpacity,
                builder: (_, child) => Opacity(opacity: _textOpacity.value, child: child),
                child: Column(
                  children: [
                    Text('Mam Buudu', style: MBText.display.copyWith(fontSize: 36)),
                    const SizedBox(height: 4),
                    Text(
                      'La mémoire vivante de votre famille',
                      style: MBText.body.copyWith(color: c.primary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 56),
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(color: c.primary, strokeWidth: 3),
                    ),
                    const SizedBox(height: MBSpace.md),
                    Text(_statusText, style: MBText.bodySmall, textAlign: TextAlign.center),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
