import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../screens/admin/membres_admin_screen.dart';
import '../screens/family_games_screen.dart';
import '../screens/galerie_screen.dart';
import '../screens/historique_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/invite_screen.dart';
import '../screens/livret_screen.dart';
import '../screens/more/more_screen.dart';
import '../screens/person_detail_screen.dart';
import '../screens/person_form_screen.dart';
import '../screens/timeline_screen.dart';
import '../screens/tree_screen.dart';
import '../screens/union_form_screen.dart';
import '../screens/wizard_screen.dart';
import '../services/api_service.dart';
import '../services/arbre_service.dart';
import '../services/auth_local_service.dart';
import '../stories/family_stories_screen.dart';
import '../theme/mb_theme.dart';
import '../widgets/family_profile_screen.dart';
import '../widgets/modern_home_screen.dart';
import '../widgets/modern_search_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/more/change_password_screen.dart';

/// Navigation principale (maquette) : 5 onglets en bas de l'écran,
/// Accueil · Arbre · Stories · Événements · Plus.
///
/// Les onglets sont construits à la première visite puis conservés
/// (IndexedStack), pour ne pas recharger l'arbre à chaque changement.
class MainShell extends StatefulWidget {
  final int initialTab;
  const MainShell({super.key, this.initialTab = 0});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Accueil'),
    (Icons.account_tree_outlined, Icons.account_tree_rounded, 'Arbre'),
    (Icons.auto_stories_outlined, Icons.auto_stories_rounded, 'Stories'),
    (Icons.event_note_outlined, Icons.event_note_rounded, 'Événements'),
    (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Plus'),
  ];

  late int _index = widget.initialTab;
  final _built = <int>{};
  int _refreshToken = 0;

  @override
  void initState() {
    super.initState();
    _built.add(_index);
    _pullOnStartup();
  }

  Future<void> _pullOnStartup() async {
    if (await ApiService.getToken() == null) return;
    try {
      await ArbreService().rafraichir();
      if (mounted) setState(() => _refreshToken++);
    } catch (_) {
      // Hors ligne : l'accueil affiche le cache local.
    }
  }

  Future<void> _refresh() async {
    try {
      await ArbreService().rafraichir();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  void _select(int i) {
    if (i == _index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _index = i;
      _built.add(i);
    });
  }

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    // Au retour d'un formulaire, l'accueil se recharge depuis le cache.
    if (mounted) setState(() => _refreshToken++);
  }

  Widget _withAppBar(String title, Widget body) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: body,
      );

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text('Vous devrez vous reconnecter pour accéder à votre arbre.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: MBColors.error),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final nav = Navigator.of(context);
    await ApiService.clearToken();
    await AuthLocalService().logout();
    nav.pushNamedAndRemoveUntil('/landing', (_) => false);
  }

  Widget _buildTab(int i) {
    switch (i) {
      case 0:
        return HomeScreen(
          refreshToken: _refreshToken,
          onRefresh: _refresh,
          actions: HomeActions(
            openTree: () => _select(1),
            openStories: () => _select(2),
            openEvents: () => _select(3),
            openMore: () => _select(4),
            openMembers: () => _push(_withAppBar('Membres', const ModernHomeScreen())),
            addMember: () => _push(const PersonFormScreen()),
            addUnion: () => _push(const UnionFormScreen()),
            invite: () => _push(const InviteScreen()),
            play: () => _push(const FamilyGamesScreen()),
            openNotifications: () => _push(const NotificationsScreen()),
            openPerson: (id) => _push(PersonDetailScreen(personneId: id)),
          ),
        );
      case 1:
        return const TreeScreen(racineId: 'root');
      case 2:
        return const FamilyStoriesScreen();
      case 3:
        return const TimelineScreen();
      default:
        return MoreScreen(
          onEditProfile: () => _push(const FamilyProfileScreen()),
          onInvite: () => _push(const InviteScreen()),
          onLogout: _logout,
          onNotifications: () => _push(const NotificationsScreen()),
          onChangePassword: () => _push(const ChangePasswordScreen()),
          famille: [
            MoreEntry(Icons.groups_rounded, 'Membres', 'Toutes les personnes de l\'arbre',
                () => _push(_withAppBar('Membres', const ModernHomeScreen()))),
            MoreEntry(Icons.search_rounded, 'Rechercher', 'Trouver un membre par nom, lieu, date',
                () => _push(const ModernSearchScreen())),
            MoreEntry(Icons.photo_library_rounded, 'Galerie', 'Toutes les photos de la famille',
                () => _push(const GalerieScreen())),
            MoreEntry(Icons.history_rounded, 'Historique', 'Journal des activités de la famille',
                () => _push(const HistoriqueScreen())),
            MoreEntry(Icons.sports_esports_rounded, 'Jeux', 'Quiz et défis familiaux',
                () => _push(const FamilyGamesScreen()),
                accent: MBColors.warning),
            MoreEntry(Icons.menu_book_rounded, 'Livret de famille', 'Exporter l\'arbre en PDF',
                () => _push(const LivretScreen()),
                accent: MBColors.terre),
          ],
          administration: [
            MoreEntry(Icons.qr_code_2_rounded, 'Inviter', 'Code famille et QR code de consultation',
                () => _push(const InviteScreen())),
            MoreEntry(Icons.manage_accounts_rounded, 'Rôles des membres',
                'Administrateurs, gestionnaires, membres', () => _push(const MembresAdminScreen())),
            MoreEntry(Icons.auto_fix_high_rounded, 'Assistant de démarrage',
                'Remplir rapidement l\'arbre', () => _push(const WizardScreen())),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              _built.contains(i) ? _buildTab(i) : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            boxShadow: [BoxShadow(color: Color(0x0D0F2A1E), blurRadius: 20, offset: Offset(0, -4))],
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: [
              for (final t in _tabs)
                NavigationDestination(
                  icon: Icon(t.$1),
                  selectedIcon: Icon(t.$2),
                  label: t.$3,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
