import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../database/personne_repository.dart';
import '../../models/personne.dart';
import '../../services/api_service.dart';
import '../../theme/mb_theme.dart';
import '../../utils/personne_ui.dart';
import '../../widgets/mb/mb_components.dart';
import 'create_membre_screen.dart';

class MembresAdminScreen extends StatefulWidget {
  const MembresAdminScreen({super.key});

  @override
  State<MembresAdminScreen> createState() => _MembresAdminScreenState();
}

class _MembresAdminScreenState extends State<MembresAdminScreen> {
  final _repo = PersonneRepository();

  List<Map<String, dynamic>> _membres = [];
  List<Personne> _personnes = [];

  bool _isLoading = true;
  String? _error;
  String _myUserId = '';
  String _myRole = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted)
      setState(() {
        _isLoading = true;
        _error = null;
      });

    final prefs = await SharedPreferences.getInstance();
    _myUserId = prefs.getString('api_user_id') ?? '';
    _myRole = prefs.getString('api_user_role') ?? '';

    try {
      final results = await Future.wait([ApiService.getFamilleMembers(), _repo.getAll()]);
      if (mounted) {
        setState(() {
          _membres = results[0] as List<Map<String, dynamic>>;
          _personnes = (results[1] as List<Personne>)
            ..sort((a, b) => a.nomComplet.compareTo(b.nomComplet));
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  bool get _canManage => _myRole == 'admin' || _myRole == 'gestionnaire';

  Set<String> get _personnesWithAccount {
    final ids = <String>{};
    for (final m in _membres) {
      final pid = m['personneId'] as String?;
      if (pid != null) ids.add(pid);
    }
    return ids;
  }

  // ── Changer le rôle ──────────────────────────────────────────────────────────

  Future<void> _changeRole(Map<String, dynamic> membre) async {
    final rawUser = membre['user'];
    if (rawUser == null) return;
    final user = Map<String, dynamic>.from(rawUser as Map);
    final userId = user['id'] as String;
    final role = membre['role'] as String? ?? 'membre';
    final nom = '${user['prenom'] ?? ''} ${user['nom'] ?? ''}'.trim();

    if (role == 'admin' || userId == _myUserId) return;

    final newRole = role == 'gestionnaire' ? 'membre' : 'gestionnaire';
    final newLabel = newRole == 'gestionnaire' ? 'Gestionnaire' : 'Membre';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Changer le rôle'),
        content: Text(
          'Passer $nom en $newLabel ?\n\n'
          '${newRole == 'gestionnaire' ? 'Il/Elle pourra créer et modifier des données.' : 'Il/Elle ne pourra plus modifier les données.'}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Passer en $newLabel'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isLoading = true);
    final err = await ApiService.changeMemberRole(userId: userId, role: newRole);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(err), backgroundColor: Colors.red));
      setState(() => _isLoading = false);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$nom est maintenant $newLabel'), backgroundColor: Colors.green),
      );
      _load();
    }
  }

  // ── FAB : ouvrir CreateMembreScreen ─────────────────────────────────────────

  Future<void> _openCreateCompte([Personne? initiale]) async {
    final withAccount = _personnesWithAccount;
    final sansCompte = _personnes.where((p) => !withAccount.contains(p.id)).toList();
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CreateMembreScreen(sansCompte: sansCompte, initiale: initiale),
      ),
    );
    if (created == true) _load();
  }

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: const Text('Rôles et accès')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? MBEmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Chargement impossible',
              message: _error!,
              actionLabel: 'Réessayer',
              onAction: _load,
            )
          : RefreshIndicator(onRefresh: _load, child: _corps(c)),
      floatingActionButton: _canManage
          ? FloatingActionButton.extended(
              onPressed: () => _openCreateCompte(),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Nouveau compte'),
            )
          : null,
    );
  }

  Widget _corps(MBThemeColors c) {
    final withAccount = _personnesWithAccount;
    final avecCompte = _membres.where((m) {
      final u = m['user'] as Map?;
      return u != null && u['id'] != _myUserId;
    }).toList();
    final sansCompte = _personnes.where((p) => !withAccount.contains(p.id)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(MBSpace.page, MBSpace.sm, MBSpace.page, 100),
      children: [
        const _Legende(),
        const SizedBox(height: MBSpace.xl),
        MBSectionHeader(title: 'Comptes (${avecCompte.length})'),
        if (avecCompte.isEmpty)
          Text('Personne d\'autre n\'a encore de compte.', style: MBText.bodySmall)
        else
          for (final m in avecCompte)
            Padding(
              padding: const EdgeInsets.only(bottom: MBSpace.sm),
              child: _carteCompte(c, m),
            ),
        if (sansCompte.isNotEmpty) ...[
          const SizedBox(height: MBSpace.xl),
          MBSectionHeader(title: 'Sans compte (${sansCompte.length})'),
          Text(
            'Ces personnes de l\'arbre ne peuvent pas encore se connecter.',
            style: MBText.bodySmall,
          ),
          const SizedBox(height: MBSpace.sm),
          for (final p in sansCompte)
            Padding(
              padding: const EdgeInsets.only(bottom: MBSpace.sm),
              child: _carteSansCompte(c, p),
            ),
        ],
      ],
    );
  }

  Widget _carteCompte(MBThemeColors c, Map<String, dynamic> membre) {
    final user = Map<String, dynamic>.from(membre['user'] as Map);
    final role = membre['role'] as String? ?? 'membre';
    final pid = membre['personneId'] as String?;
    final personne = pid != null ? _personnes.where((p) => p.id == pid).firstOrNull : null;
    final nom = personne?.nomComplet.isNotEmpty == true
        ? personne!.nomComplet
        : '${user['prenom'] ?? ''} ${user['nom'] ?? ''}'.trim();
    final contact = (user['email'] as String?)?.isNotEmpty == true
        ? user['email'] as String
        : (user['telephone'] as String? ?? '');
    final modifiable = _canManage && role != 'admin';
    return MBCard(
      padding: const EdgeInsets.all(MBSpace.md),
      child: Row(
        children: [
          MBAvatar(
            initials: personne != null
                ? PersonneUi.initiales(personne)
                : (nom.isNotEmpty ? nom[0].toUpperCase() : '?'),
            photo: personne != null ? PersonneUi.photo(personne) : null,
            size: 44,
          ),
          const SizedBox(width: MBSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nom, style: MBText.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (contact.isNotEmpty)
                  Text(
                    contact,
                    style: MBText.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: 4),
                _RoleBadge(role: role),
              ],
            ),
          ),
          if (modifiable)
            TextButton(
              onPressed: () => _changeRole(membre),
              child: Text(role == 'gestionnaire' ? 'Passer membre' : 'Passer gestionnaire'),
            ),
        ],
      ),
    );
  }

  Widget _carteSansCompte(MBThemeColors c, Personne p) {
    return MBCard(
      padding: const EdgeInsets.symmetric(horizontal: MBSpace.md, vertical: MBSpace.sm),
      child: Row(
        children: [
          MBAvatar(initials: PersonneUi.initiales(p), photo: PersonneUi.photo(p), size: 38),
          const SizedBox(width: MBSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.nomComplet,
                  style: MBText.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(PersonneUi.dates(p) ?? 'Date inconnue', style: MBText.bodySmall),
              ],
            ),
          ),
          if (_canManage && PersonneUi.estVivant(p))
            TextButton.icon(
              onPressed: () => _openCreateCompte(p),
              icon: const Icon(Icons.key_rounded, size: 16),
              label: const Text('Créer l\'accès'),
            ),
        ],
      ),
    );
  }
}

/// Rappel des trois rôles, comme sur le web.
class _Legende extends StatelessWidget {
  const _Legende();

  @override
  Widget build(BuildContext context) {
    Widget ligne(String role, String texte) => Padding(
      padding: const EdgeInsets.only(top: MBSpace.sm),
      child: Row(
        children: [
          SizedBox(
            width: 118,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _RoleBadge(role: role),
            ),
          ),
          Expanded(child: Text(texte, style: MBText.bodySmall)),
        ],
      ),
    );
    return MBCard(
      padding: const EdgeInsets.all(MBSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Qui peut faire quoi ?', style: MBText.h3),
          ligne('admin', 'Tout gérer, y compris les rôles'),
          ligne('gestionnaire', 'Ajouter et modifier l\'arbre'),
          ligne('membre', 'Consulter et partager des souvenirs'),
        ],
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  final String role;
  const _RoleBadge({required this.role});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    final (libelle, icone, fg, bg) = switch (role) {
      'admin' => ('Administrateur', Icons.shield_rounded, MBColors.terre, MBColors.terreSoft),
      'gestionnaire' => ('Gestionnaire', Icons.edit_rounded, c.primaryDark, c.primaryBg),
      _ => ('Membre', Icons.visibility_outlined, MBColors.textSecondary, MBColors.bgNeutral),
    };
    return MBPill(label: libelle, icon: icone, color: fg, background: bg, dense: true);
  }
}
