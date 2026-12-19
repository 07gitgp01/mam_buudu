import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import '../database/personne_repository.dart';
import '../database/union_repository.dart';
import '../models/personne.dart';
import '../screens/person_detail_screen.dart';
import '../services/api_service.dart';
import '../theme/mb_theme.dart';
import '../utils/personne_ui.dart';
import 'mb/mb_components.dart';

/// « Ma famille » : mon compte, la famille et son code, les chiffres de
/// l'arbre, les accès de consultation (responsables) et les derniers
/// membres ajoutés.
class FamilyProfileScreen extends StatefulWidget {
  const FamilyProfileScreen({super.key});

  @override
  State<FamilyProfileScreen> createState() => _FamilyProfileScreenState();
}

class _FamilyProfileScreenState extends State<FamilyProfileScreen> {
  bool _chargement = true;
  List<Personne> _personnes = [];
  int _unions = 0;
  String _famille = '';
  String _code = '';
  String _role = '';
  String _nom = '';
  String _contact = '';
  String? _vUser;
  String? _vPass;
  bool _voirPass = false;

  bool get _responsable => _role == 'admin' || _role == 'gestionnaire';

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final prefs = await SharedPreferences.getInstance();
    final personnes = await PersonneRepository().getAll();
    final unions = await UnionRepository().getCount();
    final role = prefs.getString('api_user_role') ?? '';
    Map<String, String>? creds;
    if (role == 'admin' || role == 'gestionnaire') {
      creds = await ApiService.getViewonlyCredentials();
    }
    if (!mounted) return;
    final email = prefs.getString('api_user_email') ?? '';
    setState(() {
      _personnes = personnes;
      _unions = unions;
      _famille = prefs.getString('api_famille_nom') ?? '';
      _code = prefs.getString('api_famille_code') ?? '';
      _role = role;
      _nom = '${prefs.getString('api_user_prenom') ?? ''} ${prefs.getString('api_user_nom') ?? ''}'
          .trim();
      _contact = email.isNotEmpty ? email : (prefs.getString('api_user_telephone') ?? '');
      _vUser = creds?['username'];
      _vPass = creds?['password'];
      _chargement = false;
    });
  }

  void _copier(String label, String valeur) {
    Clipboard.setData(ClipboardData(text: valeur));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label copié')));
  }

  void _partagerAcces() {
    Share.share(
      'Accès consultation, famille $_famille, sur l\'application Mam Buudu (lecture seule)\n'
      'Code famille : $_code\n'
      'Identifiant : $_vUser\n'
      'Mot de passe : $_vPass',
    );
  }

  String get _roleLabel => switch (_role) {
    'admin' => 'Administrateur',
    'gestionnaire' => 'Gestionnaire',
    'viewonly' => 'Consultation',
    _ => 'Membre',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: const Text('Ma famille')),
      body: _chargement
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _charger,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  MBSpace.page,
                  MBSpace.sm,
                  MBSpace.page,
                  MBSpace.xxl,
                ),
                children: [
                  _entete(c),
                  const SizedBox(height: MBSpace.lg),
                  _chiffres(),
                  if (_responsable && (_vUser?.isNotEmpty ?? false)) ...[
                    const SizedBox(height: MBSpace.xl),
                    _acces(c),
                  ],
                  if (_personnes.isNotEmpty) ...[
                    const SizedBox(height: MBSpace.xl),
                    const MBSectionHeader(title: 'Derniers ajouts'),
                    ..._recents().map(
                      (p) => Padding(
                        padding: const EdgeInsets.only(bottom: MBSpace.sm),
                        child: MBCard(
                          padding: const EdgeInsets.all(MBSpace.md),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => PersonDetailScreen(personneId: p.id)),
                          ),
                          child: Row(
                            children: [
                              MBAvatar(
                                initials: PersonneUi.initiales(p),
                                photo: PersonneUi.photo(p),
                                size: 40,
                              ),
                              const SizedBox(width: MBSpace.md),
                              Expanded(
                                child: Column(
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
                              const Icon(Icons.chevron_right_rounded, color: MBColors.textMuted),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  List<Personne> _recents() =>
      (_personnes.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt))).take(5).toList();

  Widget _entete(MBThemeColors c) {
    return Container(
      padding: const EdgeInsets.all(MBSpace.xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.primary, c.primaryDark],
        ),
        borderRadius: BorderRadius.circular(MBRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FAMILLE',
            style: MBText.overline.copyWith(color: Colors.white.withValues(alpha: 0.75)),
          ),
          const SizedBox(height: 2),
          Text(
            _famille.isEmpty ? 'Ma famille' : _famille,
            style: MBText.h1.copyWith(color: Colors.white),
          ),
          if (_code.isNotEmpty) ...[
            const SizedBox(height: MBSpace.md),
            InkWell(
              onTap: () => _copier('Code', _code),
              borderRadius: BorderRadius.circular(MBRadius.full),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(MBRadius.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Code $_code',
                      style: MBText.title.copyWith(color: Colors.white, letterSpacing: 1),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.copy_rounded, size: 16, color: Colors.white),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: MBSpace.lg),
          Divider(color: Colors.white.withValues(alpha: 0.2), height: 1),
          const SizedBox(height: MBSpace.lg),
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.white,
                child: Text(
                  _nom.isEmpty ? '?' : _nom[0].toUpperCase(),
                  style: MBText.title.copyWith(color: c.primaryDark),
                ),
              ),
              const SizedBox(width: MBSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _nom.isEmpty ? 'Moi' : _nom,
                      style: MBText.title.copyWith(color: Colors.white),
                    ),
                    if (_contact.isNotEmpty)
                      Text(
                        _contact,
                        style: MBText.bodySmall.copyWith(
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                  ],
                ),
              ),
              MBPill(
                label: _roleLabel,
                dense: true,
                color: c.primaryDark,
                background: Colors.white,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chiffres() {
    return Row(
      children: [
        Expanded(
          child: MBStatTile(
            label: 'Membres',
            value: '${_personnes.length}',
            icon: Icons.groups_rounded,
          ),
        ),
        const SizedBox(width: MBSpace.sm),
        Expanded(
          child: MBStatTile(label: 'Unions', value: '$_unions', icon: Icons.favorite_rounded),
        ),
        const SizedBox(width: MBSpace.sm),
        Expanded(
          child: MBStatTile(
            label: 'Générations',
            value: '${PersonneUi.generations(_personnes)}',
            icon: Icons.account_tree_rounded,
          ),
        ),
      ],
    );
  }

  Widget _acces(MBThemeColors c) {
    Widget ligne(String label, String valeur, {bool masque = false}) => Padding(
      padding: const EdgeInsets.only(top: MBSpace.sm),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(label, style: MBText.bodySmall)),
          Expanded(child: Text(masque && !_voirPass ? '••••••••' : valeur, style: MBText.title)),
          IconButton(
            tooltip: 'Copier',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.copy_rounded, size: 18, color: c.primary),
            onPressed: () => _copier(label, valeur),
          ),
        ],
      ),
    );
    return MBFormSection(
      icon: Icons.visibility_outlined,
      title: 'Accès consultation',
      subtitle: 'Pour voir l\'arbre sans compte personnel.',
      trailing: IconButton(
        tooltip: _voirPass ? 'Masquer' : 'Afficher',
        icon: Icon(_voirPass ? Icons.visibility_off_outlined : Icons.visibility_outlined),
        onPressed: () => setState(() => _voirPass = !_voirPass),
      ),
      children: [
        ligne('Code famille', _code),
        ligne('Identifiant', _vUser ?? ''),
        ligne('Mot de passe', _vPass ?? '', masque: true),
        const SizedBox(height: MBSpace.md),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _partagerAcces,
            icon: const Icon(Icons.share_rounded, size: 18),
            label: const Text('Partager ces accès'),
          ),
        ),
      ],
    );
  }
}
