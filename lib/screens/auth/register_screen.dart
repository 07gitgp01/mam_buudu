import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/api_service.dart';
import '../../services/auth_local_service.dart';
import '../../theme/mb_theme.dart';
import '../../widgets/mb/mb_components.dart';
import '../../widgets/phone_picker_field.dart';

/// Création d'une famille et de son compte administrateur.
///
/// Une seule page, comme sur le web : la famille, puis la personne qui la
/// crée, puis la question de récupération. Le code d'accès est généré
/// par le serveur, sauf si l'utilisateur veut le choisir.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _passwordVisible = false;
  bool _choisirCode = false;
  bool _parTelephone = false;

  final _nomFamilleCtrl = TextEditingController();
  final _codeUniqueCtrl = TextEditingController();
  final _lieuCtrl = TextEditingController();
  final _prenomCtrl = TextEditingController();
  final _nomCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _reponseSecreteCtrl = TextEditingController();
  String _telephone = '';
  String? _questionSecrete;

  // Mêmes questions que le web.
  static const List<String> _questions = [
    'Quel est le prénom de votre mère ?',
    'Quel est le nom de votre ville natale ?',
    "Quel est le nom de votre animal de compagnie d'enfance ?",
    "Quel est le prénom de votre meilleur(e) ami(e) d'enfance ?",
    'Quel est le nom de votre école primaire ?',
  ];

  @override
  void initState() {
    super.initState();
    _passwordCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [
      _nomFamilleCtrl,
      _codeUniqueCtrl,
      _lieuCtrl,
      _prenomCtrl,
      _nomCtrl,
      _emailCtrl,
      _passwordCtrl,
      _reponseSecreteCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _vide(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final email = _parTelephone ? null : _emailCtrl.text.trim();
    final error = await ApiService.register(
      nomFamille: _nomFamilleCtrl.text.trim(),
      codeUnique: _choisirCode ? _codeUniqueCtrl.text.trim().toUpperCase() : null,
      lieu: _vide(_lieuCtrl),
      email: email,
      telephone: _parTelephone ? _telephone : null,
      password: _passwordCtrl.text,
      nom: _nomCtrl.text.trim(),
      prenom: _prenomCtrl.text.trim(),
      questionSecrete: _questionSecrete!,
      reponseSecrete: _reponseSecreteCtrl.text.trim(),
    );

    if (error == null && email != null) {
      // Copie locale, comme à la connexion.
      await AuthLocalService().register(
        email: email,
        password: _passwordCtrl.text,
        nom: _nomCtrl.text.trim(),
        prenom: _prenomCtrl.text.trim(),
        questionSecrete: _questionSecrete!,
        reponseSecrete: _reponseSecreteCtrl.text.trim(),
      );
    }

    if (!mounted) return;
    setState(() => _isLoading = false);
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error), backgroundColor: MBColors.error));
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString('api_famille_code');
    if (!mounted) return;
    if (code != null) await _montrerCode(code);
    if (mounted) Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
  }

  /// Le code est la clé d'entrée des autres membres : on le montre
  /// une fois, clairement, avec un bouton pour le copier.
  Future<void> _montrerCode(String code) {
    return showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      showDragHandle: true,
      builder: (ctx) => _CodeCree(nomFamille: _nomFamilleCtrl.text.trim(), code: code),
    );
  }

  // Même calcul que le web.
  (int, String, Color) get _force {
    final p = _passwordCtrl.text;
    if (p.isEmpty) return (0, '', MBColors.border);
    var s = 0;
    if (p.length >= 8) s++;
    if (RegExp(r'[A-Z]').hasMatch(p)) s++;
    if (RegExp(r'[0-9]').hasMatch(p)) s++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) s++;
    if (s <= 1) return (1, 'Faible', MBColors.error);
    if (s == 2) return (2, 'Moyen', MBColors.warning);
    if (s == 3) return (3, 'Bon', MBColors.success);
    return (4, 'Fort', const Color(0xFF059669));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(backgroundColor: c.bgApp, title: const Text('Créer une famille')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(MBSpace.lg, MBSpace.sm, MBSpace.lg, MBSpace.xxl),
          children: [
            _entete(c),
            const SizedBox(height: MBSpace.xl),
            _sectionFamille(c),
            const SizedBox(height: MBSpace.lg),
            _sectionVous(c),
            const SizedBox(height: MBSpace.lg),
            _sectionRecuperation(c),
            const SizedBox(height: MBSpace.xl),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Déjà un compte ?', style: MBText.bodySmall),
                  TextButton(
                    onPressed: () => Navigator.pushReplacementNamed(context, '/login'),
                    child: const Text('Se connecter'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(MBSpace.lg, MBSpace.md, MBSpace.lg, MBSpace.md),
          decoration: const BoxDecoration(
            color: MBColors.surface,
            border: Border(top: BorderSide(color: MBColors.borderLight)),
          ),
          child: FilledButton.icon(
            onPressed: _isLoading ? null : _submit,
            icon: _isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.park_outlined),
            label: Text(_isLoading ? 'Création…' : 'Créer ma famille'),
          ),
        ),
      ),
    );
  }

  Widget _entete(MBThemeColors c) {
    return Column(
      children: [
        const MBLogo(size: 64),
        const SizedBox(height: MBSpace.md),
        Text("Créez l'espace de votre famille", style: MBText.h1, textAlign: TextAlign.center),
        const SizedBox(height: MBSpace.xs),
        Text(
          "Un arbre, des albums et des récits, privés et partagés avec vos proches.",
          style: MBText.body.copyWith(color: MBColors.textSecondary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: MBSpace.md),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: const [
            MBPill(label: 'Arbre interactif', icon: Icons.account_tree_outlined, dense: true),
            MBPill(label: 'Albums', icon: Icons.photo_library_outlined, dense: true),
            MBPill(label: 'Récits', icon: Icons.mic_none_rounded, dense: true),
          ],
        ),
      ],
    );
  }

  Widget _sectionFamille(MBThemeColors c) {
    return _Bloc(
      numero: 1,
      titre: 'Votre famille',
      sousTitre: 'Le nom que verront tous les membres.',
      children: [
        _Etiquette('Nom de la famille'),
        TextFormField(
          controller: _nomFamilleCtrl,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            hintText: 'Ex : Famille Diallo',
            prefixIcon: Icon(Icons.family_restroom),
          ),
          validator: (v) =>
              (v == null || v.trim().length < 2) ? 'Nom requis (2 caractères minimum)' : null,
        ),
        const SizedBox(height: MBSpace.md),
        _Etiquette('Ville ou région', facultatif: true),
        TextFormField(
          controller: _lieuCtrl,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            hintText: 'Ex : Ouagadougou, Burkina Faso',
            prefixIcon: Icon(Icons.location_on_outlined),
          ),
        ),
        const SizedBox(height: MBSpace.md),
        Container(
          decoration: BoxDecoration(
            color: c.bgMuted,
            borderRadius: BorderRadius.circular(MBRadius.md),
          ),
          child: Column(
            children: [
              SwitchListTile(
                value: _choisirCode,
                onChanged: (v) => setState(() => _choisirCode = v),
                contentPadding: const EdgeInsets.symmetric(horizontal: MBSpace.md),
                title: Text("Choisir le code d'accès", style: MBText.title),
                subtitle: Text(
                  _choisirCode
                      ? 'Lettres et chiffres, de 4 à 12 caractères.'
                      : 'Sinon, il est créé pour vous et affiché à la fin.',
                  style: MBText.bodySmall,
                ),
              ),
              if (_choisirCode)
                Padding(
                  padding: const EdgeInsets.fromLTRB(MBSpace.md, 0, MBSpace.md, MBSpace.md),
                  child: TextFormField(
                    controller: _codeUniqueCtrl,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                      LengthLimitingTextInputFormatter(12),
                      _UpperCaseFormatter(),
                    ],
                    decoration: const InputDecoration(
                      hintText: 'Ex : DIALLO2024',
                      prefixIcon: Icon(Icons.vpn_key_outlined),
                    ),
                    validator: (v) {
                      if (!_choisirCode) return null;
                      if (v == null || v.trim().length < 4) return '4 caractères minimum';
                      return null;
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionVous(MBThemeColors c) {
    final (niveau, libelle, couleur) = _force;
    return _Bloc(
      numero: 2,
      titre: 'Vous',
      sousTitre: 'Vous serez administrateur de la famille.',
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Etiquette('Prénom'),
                  TextFormField(
                    controller: _prenomCtrl,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(hintText: 'Amina'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Requis' : null,
                  ),
                ],
              ),
            ),
            const SizedBox(width: MBSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Etiquette('Nom'),
                  TextFormField(
                    controller: _nomCtrl,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(hintText: 'Diallo'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Requis' : null,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: MBSpace.md),
        _Etiquette('Pour vous connecter'),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('E-mail'),
                icon: Icon(Icons.mail_outline, size: 18),
              ),
              ButtonSegment(
                value: true,
                label: Text('Téléphone'),
                icon: Icon(Icons.phone_outlined, size: 18),
              ),
            ],
            selected: {_parTelephone},
            onSelectionChanged: (s) => setState(() => _parTelephone = s.first),
          ),
        ),
        const SizedBox(height: MBSpace.sm),
        if (_parTelephone)
          PhonePickerField(
            label: 'Numéro de téléphone',
            required: true,
            initialValue: _telephone.isEmpty ? null : _telephone,
            onChanged: (v) => _telephone = v,
          )
        else
          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              hintText: 'votre@email.com',
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: (v) {
              if (_parTelephone) return null;
              if (v == null || v.trim().isEmpty) return 'E-mail requis';
              if (!RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)*\.[a-zA-Z]{2,}$').hasMatch(v.trim())) {
                return 'E-mail invalide';
              }
              return null;
            },
          ),
        const SizedBox(height: MBSpace.md),
        _Etiquette('Mot de passe'),
        TextFormField(
          controller: _passwordCtrl,
          obscureText: !_passwordVisible,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            hintText: '8 caractères minimum',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              tooltip: _passwordVisible ? 'Masquer' : 'Afficher',
              icon: Icon(
                _passwordVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              ),
              onPressed: () => setState(() => _passwordVisible = !_passwordVisible),
            ),
          ),
          validator: (v) => (v == null || v.length < 8) ? '8 caractères minimum' : null,
        ),
        if (niveau > 0) ...[
          const SizedBox(height: MBSpace.sm),
          Row(
            children: [
              for (var i = 1; i <= 4; i++) ...[
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= niveau ? couleur : MBColors.borderLight,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                if (i < 4) const SizedBox(width: 4),
              ],
              const SizedBox(width: MBSpace.sm),
              Text(libelle, style: MBText.label.copyWith(color: couleur)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _sectionRecuperation(MBThemeColors c) {
    return _Bloc(
      numero: 3,
      titre: 'Récupération du compte',
      sousTitre: 'Elle vous servira si vous oubliez votre mot de passe.',
      children: [
        _Etiquette('Question secrète'),
        DropdownButtonFormField<String>(
          initialValue: _questionSecrete,
          isExpanded: true,
          hint: const Text('Choisissez une question'),
          decoration: const InputDecoration(prefixIcon: Icon(Icons.help_outline)),
          items: _questions
              .map(
                (q) => DropdownMenuItem(
                  value: q,
                  child: Text(q, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (v) => setState(() => _questionSecrete = v),
          validator: (v) => v == null ? 'Choisissez une question' : null,
        ),
        const SizedBox(height: MBSpace.md),
        _Etiquette('Réponse'),
        TextFormField(
          controller: _reponseSecreteCtrl,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _submit(),
          decoration: const InputDecoration(
            hintText: 'Votre réponse',
            prefixIcon: Icon(Icons.key_outlined),
          ),
          validator: (v) => (v == null || v.trim().isEmpty) ? 'La réponse est requise' : null,
        ),
      ],
    );
  }
}

/// Carte numérotée d'une étape du formulaire.
class _Bloc extends StatelessWidget {
  final int numero;
  final String titre;
  final String sousTitre;
  final List<Widget> children;

  const _Bloc({
    required this.numero,
    required this.titre,
    required this.sousTitre,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return MBCard(
      padding: const EdgeInsets.all(MBSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                child: Text('$numero', style: MBText.title.copyWith(color: Colors.white)),
              ),
              const SizedBox(width: MBSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titre, style: MBText.h3),
                    Text(sousTitre, style: MBText.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: MBSpace.lg),
          ...children,
        ],
      ),
    );
  }
}

class _Etiquette extends StatelessWidget {
  final String texte;
  final bool facultatif;
  const _Etiquette(this.texte, {this.facultatif = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(texte, style: MBText.label),
          if (facultatif) ...[
            const SizedBox(width: 6),
            Text('Facultatif', style: MBText.bodySmall.copyWith(fontSize: 11)),
          ],
        ],
      ),
    );
  }
}

/// Feuille affichée juste après la création : le code à partager.
class _CodeCree extends StatelessWidget {
  final String nomFamille;
  final String code;
  const _CodeCree({required this.nomFamille, required this.code});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(MBSpace.xl, 0, MBSpace.xl, MBSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: c.primaryBg, shape: BoxShape.circle),
              child: Icon(Icons.celebration_outlined, color: c.primary, size: 32),
            ),
            const SizedBox(height: MBSpace.md),
            Text('$nomFamille est créée', style: MBText.h2, textAlign: TextAlign.center),
            const SizedBox(height: MBSpace.xs),
            Text(
              'Donnez ce code à vos proches : ils en auront besoin pour se connecter.',
              style: MBText.body.copyWith(color: MBColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: MBSpace.lg),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: MBSpace.lg),
              decoration: BoxDecoration(
                color: c.bgMuted,
                borderRadius: BorderRadius.circular(MBRadius.lg),
                border: Border.all(color: c.primaryBorder),
              ),
              child: Column(
                children: [
                  Text("CODE D'ACCÈS", style: MBText.overline.copyWith(color: c.primary)),
                  const SizedBox(height: 4),
                  SelectableText(
                    code,
                    style: MBText.display.copyWith(letterSpacing: 3, color: c.primaryDark),
                  ),
                ],
              ),
            ),
            const SizedBox(height: MBSpace.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: code));
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('Code copié')));
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copier'),
                  ),
                ),
                const SizedBox(width: MBSpace.md),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Commencer'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: MBSpace.sm),
            Text('Vous le retrouverez dans Plus, puis Inviter.', style: MBText.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue current) {
    return current.copyWith(text: current.text.toUpperCase());
  }
}
