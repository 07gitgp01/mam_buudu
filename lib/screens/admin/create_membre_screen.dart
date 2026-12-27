import 'package:flutter/material.dart';
import '../../models/personne.dart';
import '../../services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import '../../theme/mb_theme.dart';
import '../../utils/personne_ui.dart';
import '../../widgets/mb/choix_personne.dart';
import '../../widgets/mb/mb_components.dart';
import '../../widgets/phone_picker_field.dart';

class CreateMembreScreen extends StatefulWidget {
  /// Liste des personnes sans compte parmi lesquelles choisir.
  final List<Personne> sansCompte;

  /// Personne déjà choisie (bouton « Créer l'accès » d'une ligne).
  final Personne? initiale;

  const CreateMembreScreen({super.key, required this.sansCompte, this.initiale});

  @override
  State<CreateMembreScreen> createState() => _CreateMembreScreenState();
}

class _CreateMembreScreenState extends State<CreateMembreScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  late Personne? _selected = widget.initiale;
  String _phoneNumber = '';
  String _role = 'membre';
  bool _saving = false;
  bool _showPassword = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_selected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez sélectionner un membre'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (_phoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Numéro de téléphone requis'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _saving = true);

    final p = _selected!;
    final nom = p.nomNaissance ?? p.nomUsage ?? '';
    final prenom = p.prenoms ?? '';

    Future<CreationMembre> envoyer({bool rattacher = false}) => ApiService.createMembre(
      telephone: _phoneNumber,
      email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
      nom: nom,
      prenom: prenom,
      role: _role,
      personneId: p.id,
      rattacher: rattacher,
    );

    var res = await envoyer();
    if (!mounted) return;

    // Le numéro a déjà un compte : proposer de l'utiliser plutôt que de bloquer.
    final code = res.code;
    final compteConnu = code == 'COMPTE_EXISTANT' || code == 'DEJA_MEMBRE';
    if (compteConnu) {
      final ok = await _confirmerRattachement(p, res);
      if (!mounted) return;
      if (!ok) {
        setState(() => _saving = false);
        return;
      }
      res = await envoyer(rattacher: true);
      if (!mounted) return;
    }
    setState(() => _saving = false);

    if (res.error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(res.error!), backgroundColor: MBColors.error));
      return;
    }
    if (code == 'DEJA_MEMBRE') {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Accès de ${p.prenoms ?? p.nomComplet} mis à jour')));
    } else {
      await _montrerAcces(p, compteExistant: compteConnu);
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  static String _libelleRole(Object? role) => switch (role) {
    'admin' => 'Administrateur',
    'gestionnaire' => 'Gestionnaire',
    _ => 'Membre',
  };

  Future<bool> _confirmerRattachement(Personne p, CreationMembre res) async {
    final fiche = p.nomComplet;
    final m = res.membre;
    final String titre, texte, action;
    if (m == null) {
      titre = 'Ce numéro a déjà un compte';
      texte =
          'Le numéro $_phoneNumber est déjà utilisé sur Mam Buudu. '
          'Si c\'est bien celui de $fiche, son compte peut rejoindre votre famille '
          'comme ${_libelleRole(_role)}.\n\n'
          'Cette personne garde son numéro et son mot de passe habituels. '
          'Le mot de passe provisoire ne sera pas utilisé.';
      action = 'Ajouter';
    } else {
      final nom = '${m['prenom'] ?? ''} ${m['nom'] ?? ''}'.trim();
      final change = m['role'] != m['nouveauRole'];
      titre = m['estMoi'] == true ? 'C\'est votre numéro' : 'Déjà dans la famille';
      texte =
          '${m['estMoi'] == true ? 'Votre compte' : 'Le compte de $nom'} sera relié à la fiche '
          '$fiche. ${change ? 'Son rôle passe de ${_libelleRole(m['role'])} à ${_libelleRole(m['nouveauRole'])}.' : 'Le rôle ne change pas : ${_libelleRole(m['role'])}.'}'
          '\n\nLe numéro et le mot de passe restent les mêmes.';
      action = 'Confirmer';
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titre),
        content: Text(texte),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    );
    return ok == true;
  }

  /// Récapitulatif à transmettre à la personne, avec un bouton Partager.
  Future<void> _montrerAcces(Personne p, {bool compteExistant = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString('api_famille_code') ?? '';
    if (!mounted) return;
    final texte =
        'Votre accès Mam Buudu\n'
        'Code famille : $code\n'
        'Téléphone : $_phoneNumber\n'
        '${compteExistant ? 'Mot de passe : celui que vous utilisez déjà sur Mam Buudu.' : 'Mot de passe : ${_passwordCtrl.text}\nPensez à changer le mot de passe après la première connexion.'}';
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(MBSpace.xl, 0, MBSpace.xl, MBSpace.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                compteExistant
                    ? '${p.prenoms ?? p.nomComplet} a rejoint la famille'
                    : 'Compte créé pour ${p.prenoms ?? p.nomComplet}',
                style: MBText.h2,
              ),
              const SizedBox(height: MBSpace.xs),
              Text(
                'Transmettez-lui ces informations pour sa première connexion.',
                style: MBText.bodySmall,
              ),
              const SizedBox(height: MBSpace.lg),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(MBSpace.lg),
                decoration: BoxDecoration(
                  color: ctx.mb.bgMuted,
                  borderRadius: BorderRadius.circular(MBRadius.lg),
                ),
                child: SelectableText(texte, style: MBText.body),
              ),
              const SizedBox(height: MBSpace.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Terminé'),
                    ),
                  ),
                  const SizedBox(width: MBSpace.md),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Share.share(texte),
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const Text('Partager'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _choisir() async {
    final p = await choisirPersonne(
      context,
      personnes: widget.sansCompte.where(PersonneUi.estVivant).toList(),
      titre: 'Pour qui ?',
      sousTitre: 'Les personnes de l\'arbre qui n\'ont pas encore de compte.',
      selectionId: _selected?.id,
    );
    if (p != null) setState(() => _selected = p);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final p = _selected;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: const Text('Nouveau compte')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, MBSpace.xxl),
          children: [
            MBFormSection(
              icon: Icons.person_outline_rounded,
              title: 'Pour qui ?',
              children: [
                MBCard(
                  onTap: _choisir,
                  color: p == null ? MBColors.surface : c.bgMuted,
                  border: Border.all(color: c.primaryBorder, width: 1.5),
                  padding: const EdgeInsets.all(MBSpace.md),
                  child: Row(
                    children: [
                      p == null
                          ? Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(color: c.primaryBg, shape: BoxShape.circle),
                              child: Icon(Icons.person_search_rounded, color: c.primary),
                            )
                          : MBAvatar(
                              initials: PersonneUi.initiales(p),
                              photo: PersonneUi.photo(p),
                              size: 44,
                              background: MBColors.surface,
                            ),
                      const SizedBox(width: MBSpace.md),
                      Expanded(
                        child: p == null
                            ? Text(
                                'Choisir dans l\'arbre',
                                style: MBText.title.copyWith(color: c.primary),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.nomComplet, style: MBText.title),
                                  Text(
                                    PersonneUi.dates(p) ?? 'Date inconnue',
                                    style: MBText.bodySmall,
                                  ),
                                ],
                              ),
                      ),
                      Icon(
                        p == null ? Icons.chevron_right_rounded : Icons.swap_horiz_rounded,
                        color: c.primary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: MBSpace.lg),
            MBFormSection(
              icon: Icons.shield_outlined,
              title: 'Rôle',
              subtitle: 'Modifiable plus tard.',
              children: [_RoleSelector(value: _role, onChanged: (v) => setState(() => _role = v))],
            ),
            const SizedBox(height: MBSpace.lg),
            MBFormSection(
              icon: Icons.key_rounded,
              title: 'Identifiants',
              subtitle: 'Avec le code famille, la personne se connecte par son téléphone.',
              children: [
                PhonePickerField(
                  label: 'Téléphone',
                  required: true,
                  onChanged: (v) => _phoneNumber = v,
                ),
                const SizedBox(height: MBSpace.md),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'E-mail (facultatif)',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    if (!v.contains('@')) return 'E-mail invalide';
                    return null;
                  },
                ),
                const SizedBox(height: MBSpace.md),
                TextFormField(
                  controller: _passwordCtrl,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) {
                    if (!_saving) _save();
                  },
                  obscureText: !_showPassword,
                  decoration: InputDecoration(
                    labelText: 'Mot de passe provisoire',
                    helperText: '8 caractères minimum',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      ),
                      onPressed: () => setState(() => _showPassword = !_showPassword),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 8) ? '8 caractères minimum' : null,
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.md, MBSpace.page, MBSpace.md),
          decoration: const BoxDecoration(
            color: MBColors.surface,
            border: Border(top: BorderSide(color: MBColors.borderLight)),
          ),
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.check_rounded),
            label: const Text('Créer le compte'),
          ),
        ),
      ),
    );
  }
}

// ── Sélecteur de rôle ────────────────────────────────────────────────────────

class _RoleSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _RoleSelector({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _Option(
        label: 'Membre',
        desc: 'Consulte et partage des souvenirs',
        icon: Icons.visibility_outlined,
        selected: value == 'membre',
        onTap: () => onChanged('membre'),
      ),
      const SizedBox(width: MBSpace.md),
      _Option(
        label: 'Gestionnaire',
        desc: 'Ajoute et modifie l\'arbre',
        icon: Icons.edit_rounded,
        selected: value == 'gestionnaire',
        onTap: () => onChanged('gestionnaire'),
      ),
    ],
  );
}

class _Option extends StatelessWidget {
  final String label, desc;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _Option({
    required this.label,
    required this.desc,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(MBRadius.lg),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(MBSpace.md),
          decoration: BoxDecoration(
            color: selected ? c.primaryBg : MBColors.surface,
            borderRadius: BorderRadius.circular(MBRadius.lg),
            border: Border.all(
              color: selected ? c.primary : MBColors.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: selected ? c.primary : MBColors.textSecondary),
              const SizedBox(height: MBSpace.sm),
              Text(label, style: MBText.title.copyWith(color: selected ? c.primaryDark : null)),
              Text(desc, style: MBText.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
