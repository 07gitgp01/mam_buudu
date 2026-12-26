import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../theme/mb_theme.dart';
import '../../utils/questions_secretes.dart';
import '../../widgets/mb/mb_components.dart';

/// Mot de passe oublié : par lien e-mail (comme le web) ou par la
/// question secrète choisie à l'inscription.
class ForgotPasswordScreen extends StatefulWidget {
  final String? emailInitial;
  const ForgotPasswordScreen({super.key, this.emailInitial});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _emailCtrl = TextEditingController(text: widget.emailInitial ?? '');
  final _reponseCtrl = TextEditingController();
  final _nouveauCtrl = TextEditingController();
  bool _parQuestion = false;
  bool _voir = false;
  bool _envoi = false;
  String? _question;
  bool _lienEnvoye = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _reponseCtrl.dispose();
    _nouveauCtrl.dispose();
    super.dispose();
  }

  String? _validerEmail(String? v) {
    if (v == null || v.trim().isEmpty) return 'E-mail requis';
    if (!v.contains('@') || !v.contains('.')) return 'E-mail invalide';
    return null;
  }

  Future<void> _valider() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _envoi = true);
    final String? erreur;
    if (_parQuestion) {
      erreur = await ApiService.resetPassword(
        email: _emailCtrl.text.trim().toLowerCase(),
        questionSecrete: _question!,
        reponseSecrete: _reponseCtrl.text.trim(),
        newPassword: _nouveauCtrl.text,
      );
    } else {
      erreur = await ApiService.forgotPassword(_emailCtrl.text);
    }
    if (!mounted) return;
    setState(() => _envoi = false);
    if (erreur != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(erreur), backgroundColor: MBColors.error));
      return;
    }
    if (_parQuestion) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mot de passe changé. Vous pouvez vous connecter.')),
      );
      Navigator.pop(context);
    } else {
      setState(() => _lienEnvoye = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: const Text('Mot de passe oublié')),
      body: _lienEnvoye ? _confirmation(c) : _formulaire(c),
    );
  }

  Widget _confirmation(MBThemeColors c) {
    return Padding(
      padding: const EdgeInsets.all(MBSpace.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: c.primaryBg, shape: BoxShape.circle),
            child: Icon(Icons.mark_email_read_outlined, color: c.primary, size: 36),
          ),
          const SizedBox(height: MBSpace.lg),
          Text('Vérifiez vos e-mails', style: MBText.h1, textAlign: TextAlign.center),
          const SizedBox(height: MBSpace.sm),
          Text(
            'Si un compte existe pour ${_emailCtrl.text.trim()}, un lien pour choisir '
            'un nouveau mot de passe vient d\'être envoyé. Il est valable 1 heure.',
            style: MBText.body.copyWith(color: MBColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: MBSpace.xl),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Retour à la connexion'),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _lienEnvoye = false),
            child: const Text('Je n\'ai rien reçu'),
          ),
        ],
      ),
    );
  }

  Widget _formulaire(MBThemeColors c) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, MBSpace.xxl),
        children: [
          const Center(child: MBLogo(size: 64)),
          const SizedBox(height: MBSpace.lg),
          Text(
            'Choisissez comment récupérer votre compte.',
            style: MBText.body.copyWith(color: MBColors.textSecondary),
          ),
          const SizedBox(height: MBSpace.lg),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Lien par e-mail'),
                  icon: Icon(Icons.mail_outline, size: 18),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Question secrète'),
                  icon: Icon(Icons.help_outline, size: 18),
                ),
              ],
              selected: {_parQuestion},
              onSelectionChanged: (s) => setState(() => _parQuestion = s.first),
            ),
          ),
          const SizedBox(height: MBSpace.lg),
          MBCard(
            padding: const EdgeInsets.all(MBSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'E-mail du compte',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  validator: _validerEmail,
                ),
                if (_parQuestion) ...[
                  const SizedBox(height: MBSpace.md),
                  DropdownButtonFormField<String>(
                    initialValue: _question,
                    isExpanded: true,
                    hint: const Text('Votre question secrète'),
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.help_outline)),
                    items: [
                      for (final q in [...questionsSecretes, ...anciennesQuestionsSecretes])
                        DropdownMenuItem(
                          value: q,
                          child: Text(q, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _question = v),
                    validator: (v) => v == null ? 'Choisissez votre question' : null,
                  ),
                  const SizedBox(height: MBSpace.md),
                  TextFormField(
                    controller: _reponseCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Réponse',
                      prefixIcon: Icon(Icons.key_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Réponse requise' : null,
                  ),
                  const SizedBox(height: MBSpace.md),
                  TextFormField(
                    controller: _nouveauCtrl,
                    obscureText: !_voir,
                    decoration: InputDecoration(
                      labelText: 'Nouveau mot de passe',
                      helperText: '8 caractères minimum',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _voir ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        ),
                        onPressed: () => setState(() => _voir = !_voir),
                      ),
                    ),
                    validator: (v) => (v == null || v.length < 8) ? '8 caractères minimum' : null,
                  ),
                ] else ...[
                  const SizedBox(height: MBSpace.sm),
                  Text(
                    'Vous recevrez un lien pour choisir un nouveau mot de passe.',
                    style: MBText.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: MBSpace.xl),
          FilledButton(
            onPressed: _envoi ? null : _valider,
            child: _envoi
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(_parQuestion ? 'Changer le mot de passe' : 'Envoyer le lien'),
          ),
        ],
      ),
    );
  }
}
