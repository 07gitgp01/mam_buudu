import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../theme/mb_theme.dart';
import '../../widgets/mb/mb_components.dart';

/// Changement du mot de passe de l'utilisateur connecté.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ancienCtrl = TextEditingController();
  final _nouveauCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _voir = false;
  bool _envoi = false;

  @override
  void dispose() {
    _ancienCtrl.dispose();
    _nouveauCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _envoi = true);
    final erreur = await ApiService.changePassword(
      ancien: _ancienCtrl.text,
      nouveau: _nouveauCtrl.text,
    );
    if (!mounted) return;
    setState(() => _envoi = false);
    if (erreur != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(erreur), backgroundColor: MBColors.error));
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Mot de passe changé')));
    Navigator.pop(context);
  }

  InputDecoration _deco(String label, {String? helper}) => InputDecoration(
    labelText: label,
    helperText: helper,
    prefixIcon: const Icon(Icons.lock_outline),
    suffixIcon: IconButton(
      tooltip: _voir ? 'Masquer' : 'Afficher',
      icon: Icon(_voir ? Icons.visibility_off_outlined : Icons.visibility_outlined),
      onPressed: () => setState(() => _voir = !_voir),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: const Text('Mot de passe')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, MBSpace.xxl),
          children: [
            MBFormSection(
              icon: Icons.lock_reset_rounded,
              title: 'Changer le mot de passe',
              subtitle: 'Vous resterez connecté sur cet appareil.',
              children: [
                TextFormField(
                  controller: _ancienCtrl,
                  obscureText: !_voir,
                  decoration: _deco('Mot de passe actuel'),
                  validator: (v) => (v == null || v.isEmpty) ? 'Requis' : null,
                ),
                const SizedBox(height: MBSpace.md),
                TextFormField(
                  controller: _nouveauCtrl,
                  obscureText: !_voir,
                  decoration: _deco('Nouveau mot de passe', helper: '8 caractères minimum'),
                  validator: (v) {
                    if (v == null || v.length < 8) return '8 caractères minimum';
                    if (v == _ancienCtrl.text) return 'Choisissez un mot de passe différent';
                    return null;
                  },
                ),
                const SizedBox(height: MBSpace.md),
                TextFormField(
                  controller: _confirmCtrl,
                  obscureText: !_voir,
                  decoration: _deco('Confirmer le nouveau mot de passe'),
                  validator: (v) =>
                      v != _nouveauCtrl.text ? 'Les deux mots de passe sont différents' : null,
                ),
              ],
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
                  : const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}
