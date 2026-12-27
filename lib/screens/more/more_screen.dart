import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/biometric_service.dart';
import '../../theme/mb_theme.dart';
import '../../widgets/mb/mb_components.dart';

/// Une entrée du menu « Plus ».
class MoreEntry {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? accent;
  const MoreEntry(this.icon, this.title, this.subtitle, this.onTap, {this.accent});
}

/// Onglet « Plus » (maquette « Settings ») : carte d'identité, choix du
/// thème (mêmes palettes que le web), accès aux autres fonctions et
/// déconnexion.
class MoreScreen extends StatefulWidget {
  final List<MoreEntry> famille;
  final List<MoreEntry> administration;
  final VoidCallback onEditProfile;
  final VoidCallback onInvite;
  final VoidCallback onLogout;
  final VoidCallback onNotifications;
  final VoidCallback onChangePassword;

  const MoreScreen({
    super.key,
    required this.famille,
    required this.administration,
    required this.onEditProfile,
    required this.onInvite,
    required this.onLogout,
    required this.onNotifications,
    required this.onChangePassword,
  });

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  String _nom = '';
  String _initiales = '?';
  String _email = '';
  String _tel = '';
  String _role = '';
  String _famille = '';
  bool _empreinteDisponible = false;
  bool _empreinteActive = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final prenom = prefs.getString('api_user_prenom') ?? '';
    final nom = prefs.getString('api_user_nom') ?? '';
    if (!mounted) return;
    setState(() {
      _nom = '$prenom $nom'.trim();
      _initiales = '${prenom.isNotEmpty ? prenom[0] : ''}${nom.isNotEmpty ? nom[0] : ''}'
          .toUpperCase();
      _email = prefs.getString('api_user_email') ?? '';
      _tel = prefs.getString('api_user_telephone') ?? '';
      _role = prefs.getString('api_user_role') ?? '';
      _famille = prefs.getString('api_famille_nom') ?? '';
    });
    final disponible = await BiometricService.isAvailable();
    final active = await BiometricService.isEnabled();
    if (!mounted) return;
    setState(() {
      _empreinteDisponible = disponible;
      _empreinteActive = active;
    });
  }

  Future<void> _changerEmpreinte(bool activer) async {
    if (activer &&
        !await BiometricService.authenticate(reason: 'Confirmez votre empreinte')) {
      return;
    }
    await BiometricService.setEnabled(activer);
    if (mounted) setState(() => _empreinteActive = activer);
  }

  String get _roleLabel => switch (_role) {
    'admin' => 'Administrateur',
    'gestionnaire' => 'Gestionnaire',
    'viewonly' => 'Consultation',
    _ => 'Membre',
  };

  bool get _isAdmin => _role == 'admin' || _role == 'gestionnaire';

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      appBar: MBTopBar(section: 'Plus'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(MBSpace.page, 8, MBSpace.page, 32),
        children: [
          // ── Carte d'identité ─────────────────────────────────────
          MBCard(
            padding: const EdgeInsets.all(20),
            radius: BorderRadius.circular(MBRadius.hero),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white, c.primaryBg],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    MBAvatar(
                      initials: _initiales.isEmpty ? '?' : _initiales,
                      size: 68,
                      ring: true,
                      ringColor: c.primary,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_nom.isEmpty ? 'Utilisateur' : _nom, style: MBText.h2),
                          const SizedBox(height: 4),
                          MBPill(
                            label: _roleLabel,
                            dense: true,
                            color: MBColors.terre,
                            background: MBColors.terreBg,
                          ),
                          const SizedBox(height: 6),
                          if (_email.isNotEmpty)
                            Text(
                              _email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MBText.bodySmall,
                            ),
                          if (_tel.isNotEmpty) Text(_tel, style: MBText.bodySmall),
                          if (_famille.isNotEmpty)
                            Text(
                              'Famille $_famille',
                              style: MBText.bodySmall.copyWith(color: c.primaryDark),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: widget.onEditProfile,
                        icon: const Icon(Icons.family_restroom_rounded, size: 18),
                        label: const Text('Infos famille'),
                      ),
                    ),
                    if (_isAdmin) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: widget.onInvite,
                          icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                          label: const Text('Inviter'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: MBSpace.xl),

          // ── Apparence ────────────────────────────────────────────
          MBSectionHeader(
            title: 'Apparence',
            trailing: MBPill(label: '${MBPalette.all.length} thèmes', dense: true),
          ),
          Text('Les mêmes couleurs que sur le site web.', style: MBText.bodySmall),
          const SizedBox(height: 12),
          ValueListenableBuilder<MBPalette>(
            valueListenable: MBThemeController.instance,
            builder: (context, current, _) => MBCard(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final p in MBPalette.all)
                      _Swatch(
                        palette: p,
                        selected: p.name == current.name,
                        onTap: () => MBThemeController.instance.select(p),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: MBSpace.xl),

          // ── Famille ──────────────────────────────────────────────
          const MBSectionHeader(title: 'Ma famille'),
          _Group(entries: widget.famille),
          if (_isAdmin && widget.administration.isNotEmpty) ...[
            const SizedBox(height: MBSpace.xl),
            const MBSectionHeader(title: 'Administration'),
            _Group(entries: widget.administration),
          ],
          const SizedBox(height: MBSpace.xl),

          // ── Compte ───────────────────────────────────────────────
          const MBSectionHeader(title: 'Compte'),
          if (_empreinteDisponible && _role != 'viewonly') ...[
            MBCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                value: _empreinteActive,
                onChanged: _changerEmpreinte,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                secondary: Icon(Icons.fingerprint_rounded, color: c.primary, size: 28),
                title: Text('Connexion par empreinte', style: MBText.title),
                subtitle: const Text('Ouvrir l\'application sans mot de passe'),
              ),
            ),
            const SizedBox(height: 12),
          ],
          _Group(
            entries: [
              if (_role != 'viewonly') ...[
                MoreEntry(
                  Icons.notifications_none_rounded,
                  'Notifications',
                  'Anniversaires et nouveautés de la famille',
                  widget.onNotifications,
                ),
                MoreEntry(
                  Icons.lock_reset_rounded,
                  'Mot de passe',
                  'Changer votre mot de passe',
                  widget.onChangePassword,
                ),
              ],
              MoreEntry(
                Icons.logout_rounded,
                'Se déconnecter',
                'Fermer la session sur cet appareil',
                widget.onLogout,
                accent: MBColors.error,
              ),
            ],
          ),
          const SizedBox(height: MBSpace.xl),
          Center(
            child: Column(
              children: [
                const MBLogo(size: 40),
                const SizedBox(height: 8),
                Text('Mam Buudu', style: MBText.title),
                Text('La mémoire vivante de votre famille', style: MBText.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  final MBPalette palette;
  final bool selected;
  final VoidCallback onTap;
  const _Swatch({required this.palette, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = palette.name == 'blanc' ? const Color(0xFFE2E8F0) : palette.primary;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Thème ${palette.label}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(MBRadius.lg),
        child: SizedBox(
          width: 64,
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? palette.primaryDark : Colors.transparent,
                    width: 3,
                  ),
                  boxShadow: selected ? MBShadow.md : null,
                ),
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        color: palette.name == 'blanc' ? palette.primaryDark : Colors.white,
                      )
                    : null,
              ),
              const SizedBox(height: 6),
              Text(
                palette.label,
                style: MBText.label.copyWith(
                  fontSize: 11,
                  color: selected ? palette.primaryDark : MBColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final List<MoreEntry> entries;
  const _Group({required this.entries});

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return MBCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const Divider(indent: 68),
            ListTile(
              onTap: entries[i].onTap,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: (entries[i].accent ?? c.primary).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(MBRadius.lg),
                ),
                child: Icon(entries[i].icon, color: entries[i].accent ?? c.primary, size: 22),
              ),
              title: Text(
                entries[i].title,
                style: MBText.title.copyWith(
                  color: entries[i].accent == MBColors.error
                      ? MBColors.error
                      : MBColors.textPrimary,
                ),
              ),
              subtitle: Text(entries[i].subtitle),
              trailing: const Icon(Icons.chevron_right_rounded, color: MBColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}
