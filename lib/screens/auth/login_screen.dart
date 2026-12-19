import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/api_service.dart';
import '../../services/auth_local_service.dart';
import '../../services/arbre_service.dart';
import '../../services/biometric_service.dart';
import '../../services/google_auth_service.dart';
import '../../widgets/phone_picker_field.dart';
import 'qr_scan_screen.dart';
import '../../theme/mb_theme.dart';
import '../../widgets/mb/mb_components.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  final _familleCodeCtrl = TextEditingController();
  FamilleInfo? _familleSelectionnee;

  // Tab 0 — email
  final _emailCtrl = TextEditingController();
  final _pwEmailCtrl = TextEditingController();
  bool _showPwEmail = false;

  // Tab 1 — téléphone
  String _phoneNumber = '';
  final _pwPhoneCtrl = TextEditingController();
  bool _showPwPhone = false;

  // Tab 2 — username
  final _usernameCtrl = TextEditingController();
  final _pwUsernameCtrl = TextEditingController();
  bool _showPwUsername = false;

  bool _isLoading = false;

  final _credFormKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _familleCodeCtrl.dispose();
    _emailCtrl.dispose();
    _pwEmailCtrl.dispose();
    _pwPhoneCtrl.dispose();
    _usernameCtrl.dispose();
    _pwUsernameCtrl.dispose();
    super.dispose();
  }

  // ── Famille ───────────────────────────────────────────────────────────────

  void _selectFamille(FamilleInfo f, {String? code}) {
    HapticFeedback.lightImpact();
    setState(() {
      _familleSelectionnee = f;
      if (code != null) _familleCodeCtrl.text = code;
    });
  }

  Future<void> _verifierCode() async {
    final code = _familleCodeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() => _isLoading = true);
    final f = await ApiService.getFamilleByCode(code);
    if (mounted) setState(() => _isLoading = false);
    if (f != null) {
      _selectFamille(f, code: code);
    } else {
      _showErr('Code famille introuvable. Vérifiez-le auprès de votre administrateur.');
    }
  }

  // ── Connexion ─────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    if (!_credFormKey.currentState!.validate()) return;

    final familleCode = _familleCodeCtrl.text.trim().toUpperCase();
    final tab = _tabCtrl.index;

    setState(() => _isLoading = true);

    final serverOk = await ApiService.isServerReachable();
    String? error;

    if (serverOk) {
      if (tab == 0) {
        error = await ApiService.login(
          familleCode: familleCode,
          password: _pwEmailCtrl.text,
          email: _emailCtrl.text.trim(),
        );
      } else if (tab == 1) {
        if (_phoneNumber.isEmpty) {
          setState(() => _isLoading = false);
          _showErr('Numéro de téléphone requis');
          return;
        }
        error = await ApiService.login(
          familleCode: familleCode,
          password: _pwPhoneCtrl.text,
          telephone: _phoneNumber,
        );
      } else {
        error = await ApiService.login(
          familleCode: familleCode,
          password: _pwUsernameCtrl.text,
          username: _usernameCtrl.text.trim(),
        );
      }
    } else {
      // Fallback hors-ligne (email uniquement)
      final local = AuthLocalService();
      final identifiant = tab == 0
          ? _emailCtrl.text.trim()
          : tab == 1
          ? _phoneNumber
          : _usernameCtrl.text.trim();
      final pw = tab == 0
          ? _pwEmailCtrl.text
          : tab == 1
          ? _pwPhoneCtrl.text
          : _pwUsernameCtrl.text;
      final ok = await local.login(identifiant, pw);
      if (!ok) error = 'Identifiant ou mot de passe incorrect (mode hors-ligne)';
    }

    if (mounted) setState(() => _isLoading = false);
    if (error != null) {
      _showErr(error);
      return;
    }

    await _finaliserConnexion(serverOk: serverOk);
  }

  /// Étapes communes après une connexion réussie (mot de passe ou Google).
  Future<void> _finaliserConnexion({required bool serverOk}) async {
    // L'arbre est chargé pour tous (lecture seule compris) ; pas de biométrie en lecture seule
    final viewonly = await ApiService.isViewonly();
    if (serverOk) {
      if (mounted) {
        setState(() => _isLoading = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chargement de vos données...'),
            duration: Duration(seconds: 10),
          ),
        );
      }
      try {
        await ArbreService().rafraichir();
      } catch (_) {
        // Hors ligne : l'app s'ouvre sur le cache et réessaiera au démarrage.
      }
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        setState(() => _isLoading = false);
      }
    }

    if (!mounted) return;

    // Profil non complété → rediriger vers completion
    final profileComplete = await ApiService.hasCompletedProfile();
    if (!profileComplete && mounted) {
      Navigator.pushReplacementNamed(context, '/complete_profile');
      return;
    }

    if (!viewonly) await _offerBiometric();
    if (mounted) Navigator.pushReplacementNamed(context, '/home');
  }

  // ── Connexion avec Google ─────────────────────────────────────────────────

  Future<void> _connexionGoogle({String? familleCode}) async {
    setState(() => _isLoading = true);
    String? idToken;
    try {
      idToken = await GoogleAuthService.obtenirIdToken();
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
      _showErr('Connexion avec Google impossible : $e');
      return;
    }
    if (idToken == null) {
      // Annulé par l'utilisateur
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    await _envoyerJetonGoogle(idToken, familleCode: familleCode);
  }

  Future<void> _envoyerJetonGoogle(String idToken, {String? familleCode}) async {
    if (mounted) setState(() => _isLoading = true);
    final res = await ApiService.loginWithGoogle(idToken: idToken, familleCode: familleCode);
    if (mounted) setState(() => _isLoading = false);
    if (!mounted) return;

    if (res.ok) {
      await _finaliserConnexion(serverOk: true);
      return;
    }
    if (res.familles.isNotEmpty) {
      final code = await _choisirFamille(res.familles);
      if (code != null) await _envoyerJetonGoogle(idToken, familleCode: code);
      return;
    }
    if (res.noAccount) {
      await _proposerCreationGoogle(idToken, res);
      return;
    }
    _showErr(res.error ?? 'Connexion avec Google impossible');
  }

  Future<String?> _choisirFamille(List<GoogleFamille> familles) {
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Vous êtes membre de plusieurs familles. Laquelle ouvrir ?'),
            ),
            for (final f in familles)
              ListTile(
                leading: const Icon(Icons.family_restroom),
                title: Text(f.nom),
                subtitle: Text(f.codeUnique),
                onTap: () => Navigator.pop(ctx, f.codeUnique),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _proposerCreationGoogle(String idToken, GoogleLoginResult res) async {
    final nomFamilleCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final creer = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aucun compte trouvé'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Aucun compte Mam Buudu n\'est lié à ${res.email ?? 'ce compte Google'}.\n\n'
                'Si un proche gère déjà votre famille, demandez-lui de vous ajouter avec cette adresse. '
                'Sinon, créez votre espace familial :',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: nomFamilleCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nom de la famille *',
                  hintText: 'Ex : Famille Diallo',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Nom requis' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Créer mon espace'),
          ),
        ],
      ),
    );
    final nomFamille = nomFamilleCtrl.text.trim();
    nomFamilleCtrl.dispose();
    if (creer != true || !mounted) return;

    setState(() => _isLoading = true);
    final err = await ApiService.registerWithGoogle(
      idToken: idToken,
      nomFamille: nomFamille,
      prenom: res.prenom,
      nom: res.nom,
    );
    if (mounted) setState(() => _isLoading = false);
    if (err != null) {
      _showErr(err);
      return;
    }
    await _finaliserConnexion(serverOk: true);
  }

  Future<void> _offerBiometric() async {
    if (!await BiometricService.isAvailable()) return;
    if (await BiometricService.isEnabled()) return;
    if (!mounted) return;

    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Connexion par empreinte'),
        content: const Text(
          "Voulez-vous activer la connexion par empreinte digitale pour les prochaines ouvertures ?",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Plus tard')),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.fingerprint),
            label: const Text('Activer'),
          ),
        ],
      ),
    );

    if (accepted == true) {
      final ok = await BiometricService.authenticate(reason: 'Confirmez votre empreinte');
      if (ok) {
        await BiometricService.setEnabled(true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Connexion par empreinte activée'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    }
  }

  void _showErr(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      appBar: AppBar(
        leading: Navigator.canPop(context)
            ? IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close))
            : null,
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _credFormKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(MBSpace.xl, 0, MBSpace.xl, MBSpace.xl),
            children: [
              // ── En-tête ───────────────────────────────────────────
              const Center(child: MBLogo(size: 84)),
              const SizedBox(height: 16),
              Text(
                'Bon retour dans la famille',
                textAlign: TextAlign.center,
                style: MBText.display,
              ),
              const SizedBox(height: 6),
              Text(
                'Connectez-vous pour retrouver l\'arbre et la mémoire vivante de votre famille.',
                textAlign: TextAlign.center,
                style: MBText.bodySmall.copyWith(fontSize: 14),
              ),
              const SizedBox(height: MBSpace.xl),

              if (GoogleAuthService.isConfigured) ...[_googleButton(), const SizedBox(height: 12)],

              // ── Accès rapide par QR code (maquette) ───────────────
              MBCard(
                color: c.primaryBg,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const QrScanScreen()),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(MBRadius.lg),
                      ),
                      child: Icon(Icons.qr_code_scanner_rounded, color: c.primary, size: 28),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(child: Text('Scanner le QR code', style: MBText.title)),
                              const SizedBox(width: 6),
                              const MBPill(
                                label: 'Instantané',
                                dense: true,
                                color: MBColors.terre,
                                background: MBColors.terreBg,
                              ),
                            ],
                          ),
                          Text(
                            'Accès consultation partagé par votre famille.',
                            style: MBText.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: MBColors.textMuted),
                  ],
                ),
              ),
              const SizedBox(height: MBSpace.xl),
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'OU AVEC VOS IDENTIFIANTS',
                      style: MBText.overline.copyWith(color: MBColors.textSecondary),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: MBSpace.xl),

              // ── Code famille ──────────────────────────────────────
              Row(
                children: [
                  Expanded(child: Text('Code famille', style: MBText.title)),
                  Text('Fourni par votre administrateur', style: MBText.bodySmall),
                ],
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _familleCodeCtrl,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9-]')),
                  _UpperCaseFormatter(),
                ],
                decoration: InputDecoration(
                  hintText: 'Ex : DIALLO-2024',
                  prefixIcon: const Icon(Icons.groups_outlined),
                  suffixIcon: _familleSelectionnee != null
                      ? Icon(Icons.check_circle_rounded, color: c.primary)
                      : null,
                  helperText: _familleSelectionnee != null
                      ? 'Famille ${_familleSelectionnee!.nom}'
                      : null,
                  helperStyle: MBText.label.copyWith(color: c.primaryDark),
                ),
                onChanged: (_) {
                  if (_familleSelectionnee != null) setState(() => _familleSelectionnee = null);
                },
                onEditingComplete: () {
                  FocusScope.of(context).nextFocus();
                  _verifierCode();
                },
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Le code famille est requis' : null,
              ),
              const SizedBox(height: MBSpace.lg),

              // ── Identifiant : Email / Téléphone / Username (web) ──
              Text('Identifiant', style: MBText.title),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Email'), icon: Icon(Icons.email_outlined)),
                  ButtonSegment(value: 1, label: Text('Tél.'), icon: Icon(Icons.phone_outlined)),
                  ButtonSegment(value: 2, label: Text('Nom'), icon: Icon(Icons.badge_outlined)),
                ],
                selected: {_tabCtrl.index},
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: c.bgMuted,
                  selectedForegroundColor: c.primaryDark,
                ),
                onSelectionChanged: (v) => setState(() => _tabCtrl.index = v.first),
              ),
              const SizedBox(height: 12),
              if (_tabCtrl.index == 0)
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    hintText: 'amina@exemple.com',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (v) {
                    if (_tabCtrl.index != 0) return null;
                    if (v == null || v.trim().isEmpty) return 'Email requis';
                    if (!v.contains('@')) return 'Email invalide';
                    return null;
                  },
                )
              else if (_tabCtrl.index == 1)
                PhonePickerField(
                  label: 'Téléphone',
                  required: true,
                  onChanged: (v) => _phoneNumber = v,
                )
              else
                TextFormField(
                  controller: _usernameCtrl,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    hintText: 'ex : famille.bado',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  validator: (v) {
                    if (_tabCtrl.index != 2) return null;
                    if (v == null || v.trim().isEmpty) return 'Nom d\'utilisateur requis';
                    return null;
                  },
                ),
              const SizedBox(height: MBSpace.lg),

              // ── Mot de passe ──────────────────────────────────────
              Row(
                children: [
                  Expanded(child: Text('Mot de passe', style: MBText.title)),
                  GestureDetector(
                    onTap: _showResetDialog,
                    child: Text(
                      'Mot de passe oublié ?',
                      style: MBText.label.copyWith(color: c.primary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _passwordField(),
              const SizedBox(height: MBSpace.xl),
              FilledButton(
                onPressed: _isLoading ? null : _submitAvecCode,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Se connecter'),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 20),
                        ],
                      ),
              ),
              const SizedBox(height: MBSpace.xl),

              // ── Inscription ───────────────────────────────────────
              MBCard(
                color: MBColors.terreSoft,
                child: Row(
                  children: [
                    const Icon(Icons.park_outlined, color: MBColors.terre),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Pas encore de famille ?', style: MBText.title),
                          Text(
                            'Créez l\'arbre de votre famille en 2 minutes.',
                            style: MBText.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pushReplacementNamed(context, '/register'),
                      style: TextButton.styleFrom(foregroundColor: MBColors.terre),
                      child: const Text('Créer'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: MBSpace.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 14, color: MBColors.textMuted),
                  const SizedBox(width: 6),
                  Text('Espace privé, réservé à votre famille', style: MBText.bodySmall),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Le mot de passe saisi, quel que soit l'identifiant choisi.
  TextEditingController get _pwCtrl => switch (_tabCtrl.index) {
    0 => _pwEmailCtrl,
    1 => _pwPhoneCtrl,
    _ => _pwUsernameCtrl,
  };

  bool get _showPw => switch (_tabCtrl.index) {
    0 => _showPwEmail,
    1 => _showPwPhone,
    _ => _showPwUsername,
  };

  Widget _passwordField() {
    return TextFormField(
      key: ValueKey('pw-${_tabCtrl.index}'),
      controller: _pwCtrl,
      obscureText: !_showPw,
      autofillHints: const [AutofillHints.password],
      onFieldSubmitted: (_) => _submitAvecCode(),
      decoration: InputDecoration(
        hintText: '••••••••',
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        suffixIcon: IconButton(
          icon: Icon(_showPw ? Icons.visibility_off_outlined : Icons.visibility_outlined),
          onPressed: () => setState(() {
            switch (_tabCtrl.index) {
              case 0:
                _showPwEmail = !_showPwEmail;
              case 1:
                _showPwPhone = !_showPwPhone;
              default:
                _showPwUsername = !_showPwUsername;
            }
          }),
        ),
      ),
      validator: (v) => (v == null || v.isEmpty) ? 'Mot de passe requis' : null,
    );
  }

  Future<void> _submitAvecCode() async {
    FocusScope.of(context).unfocus();
    await _submit();
  }

  Widget _googleButton() {
    return OutlinedButton.icon(
      onPressed: _isLoading
          ? null
          : () => _connexionGoogle(
              familleCode: _familleCodeCtrl.text.trim().isEmpty
                  ? null
                  : _familleCodeCtrl.text.trim().toUpperCase(),
            ),
      icon: const Text(
        'G',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF4285F4)),
      ),
      label: const Text('Continuer avec Google'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        foregroundColor: MBColors.textPrimary,
        side: const BorderSide(color: MBColors.border),
        backgroundColor: Colors.white,
      ),
    );
  }

  // ── Reset password ────────────────────────────────────────────────────────

  void _showResetDialog() {
    final emailCtrl = TextEditingController();
    String? question;
    final reponseCtrl = TextEditingController();
    final newPwCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    const questions = [
      'Quel est le nom de votre premier animal de compagnie ?',
      'Dans quelle ville êtes-vous né(e) ?',
      'Quel est le nom de votre professeur préféré ?',
      'Quelle est votre couleur préférée ?',
      'Quel est le plat préféré de votre enfance ?',
      "Quel est le nom de votre meilleure amie d'enfance ?",
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Réinitialiser le mot de passe'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) => (v == null || v.isEmpty) ? 'Requis' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(
                      labelText: 'Question secrète',
                      border: OutlineInputBorder(),
                    ),
                    isExpanded: true,
                    items: questions
                        .map(
                          (q) => DropdownMenuItem(
                            value: q,
                            child: Text(
                              q,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setS(() => question = v),
                    validator: (v) => v == null ? 'Requis' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: reponseCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Réponse',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.isEmpty) ? 'Requis' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: newPwCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nouveau mot de passe',
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true,
                    validator: (v) => (v == null || v.length < 8) ? 'Minimum 8 car.' : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate() || question == null) return;
                Navigator.pop(ctx);
                final err = await ApiService.resetPassword(
                  email: emailCtrl.text.trim(),
                  questionSecrete: question!,
                  reponseSecrete: reponseCtrl.text.trim(),
                  newPassword: newPwCtrl.text,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(err ?? 'Mot de passe réinitialisé'),
                      backgroundColor: err != null ? Colors.red : Colors.green,
                    ),
                  );
                }
              },
              child: const Text('Réinitialiser'),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue current) =>
      current.copyWith(text: current.text.toUpperCase());
}
