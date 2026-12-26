import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../theme/mb_theme.dart';
import '../widgets/mb/mb_components.dart';
import '../services/api_service.dart';

/// Écran d'invitation : affiche le code famille et un QR code permettant à
/// un proche de rejoindre l'app directement en lecture seule (scan → login
/// automatique avec les identifiants "viewonly" de la famille).
class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key});

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  bool _isLoading = true;
  bool _isRegenerating = false;
  String? _familleCode;
  String? _viewonlyUsername;
  String? _viewonlyPassword;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final creds = await ApiService.getViewonlyCredentials();
    if (!mounted) return;
    setState(() {
      _familleCode = creds?['familleCode'];
      _viewonlyUsername = creds?['username'];
      _viewonlyPassword = creds?['password'];
      _isLoading = false;
    });
  }

  String? get _qrPayload {
    if (_familleCode == null || _viewonlyUsername == null || _viewonlyPassword == null) return null;
    return Uri(
      scheme: 'mambuudu',
      host: 'join',
      queryParameters: {'code': _familleCode, 'u': _viewonlyUsername, 'p': _viewonlyPassword},
    ).toString();
  }

  Future<void> _regenerate() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Régénérer le mot de passe'),
        content: const Text(
          "L'ancien QR code et l'ancien mot de passe lecture seule ne fonctionneront plus. Continuer ?",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Régénérer')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isRegenerating = true);
    final creds = await ApiService.regenerateViewonlyPassword();
    if (!mounted) return;
    setState(() {
      if (creds != null) {
        _familleCode = creds['familleCode'];
        _viewonlyUsername = creds['username'];
        _viewonlyPassword = creds['password'];
      }
      _isRegenerating = false;
    });
  }

  void _copyCode() {
    if (_familleCode == null) return;
    Clipboard.setData(ClipboardData(text: _familleCode!));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code copié')));
  }

  void _partager() {
    if (_familleCode == null) return;
    Share.share(
      'Rejoignez notre famille sur Mam Buudu. Code famille : $_familleCode\n'
      'Pour consulter l\'arbre, scannez le QR code que je vous montrerai.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mb;
    return Scaffold(
      backgroundColor: c.bgApp,
      appBar: AppBar(title: const Text('Inviter la famille')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _familleCode == null
          ? const MBEmptyState(
              icon: Icons.lock_outline_rounded,
              title: 'Réservé aux responsables',
              message: 'Seuls les administrateurs et gestionnaires peuvent inviter.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                MBSpace.page,
                MBSpace.sm,
                MBSpace.page,
                MBSpace.xxl,
              ),
              children: [
                MBCard(
                  padding: const EdgeInsets.all(MBSpace.xl),
                  child: Column(
                    children: [
                      const MBPill(
                        label: 'Consultation',
                        icon: Icons.visibility_outlined,
                        dense: true,
                      ),
                      const SizedBox(height: MBSpace.md),
                      Text('Scannez pour voir l\'arbre', style: MBText.h2),
                      const SizedBox(height: 4),
                      Text(
                        'Depuis l\'écran de connexion, « Scanner le QR code ». '
                        'Accès en lecture seule, sans créer de compte.',
                        style: MBText.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: MBSpace.lg),
                      Container(
                        padding: const EdgeInsets.all(MBSpace.md),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(MBRadius.lg),
                          border: Border.all(color: c.primaryBorder, width: 2),
                        ),
                        child: QrImageView(
                          data: _qrPayload!,
                          size: 210,
                          backgroundColor: Colors.white,
                          eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: c.primaryDark),
                          dataModuleStyle: QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: c.night,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: MBSpace.lg),
                MBCard(
                  padding: const EdgeInsets.all(MBSpace.lg),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('CODE FAMILLE', style: MBText.overline.copyWith(color: c.primary)),
                            const SizedBox(height: 2),
                            // Le code tient sur une ligne, même long.
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: SelectableText(
                                _familleCode!,
                                maxLines: 1,
                                style: MBText.h1.copyWith(letterSpacing: 2, color: c.primaryDark),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Copier',
                        style: IconButton.styleFrom(
                          backgroundColor: c.primaryBg,
                          foregroundColor: c.primaryDark,
                        ),
                        onPressed: _copyCode,
                        icon: const Icon(Icons.copy_rounded),
                      ),
                      const SizedBox(width: MBSpace.sm),
                      IconButton.filled(
                        tooltip: 'Partager',
                        onPressed: _partager,
                        icon: const Icon(Icons.share_rounded),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: MBSpace.md),
                Container(
                  padding: const EdgeInsets.all(MBSpace.md),
                  decoration: BoxDecoration(
                    color: MBColors.terreSoft,
                    borderRadius: BorderRadius.circular(MBRadius.lg),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline_rounded, color: MBColors.terre, size: 20),
                      const SizedBox(width: MBSpace.sm),
                      Expanded(
                        child: Text(
                          'Pour qu\'un proche puisse aussi modifier l\'arbre, créez-lui un compte '
                          'dans « Rôles des membres ». Il se connectera avec ce code.',
                          style: MBText.bodySmall.copyWith(color: MBColors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: MBSpace.xl),
                TextButton.icon(
                  onPressed: _isRegenerating ? null : _regenerate,
                  style: TextButton.styleFrom(foregroundColor: MBColors.textSecondary),
                  icon: _isRegenerating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                  label: const Text('Changer le QR code (l\'ancien ne marchera plus)'),
                ),
              ],
            ),
    );
  }
}
