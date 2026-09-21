import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../theme/family_connect_theme.dart';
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
      queryParameters: {
        'code': _familleCode,
        'u': _viewonlyUsername,
        'p': _viewonlyPassword,
      },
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

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Scaffold(
      appBar: AppBar(title: const Text('Inviter')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _familleCode == null
              ? Center(
                  child: Text(
                    "Accès réservé aux administrateurs/gestionnaires.",
                    style: FamilyConnectTheme.bodyMedium.copyWith(color: onSurface.withValues(alpha: 0.6)),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(
                        'Scannez ce QR code pour rejoindre la famille en lecture seule',
                        textAlign: TextAlign.center,
                        style: FamilyConnectTheme.bodyMedium.copyWith(color: onSurface.withValues(alpha: 0.8)),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: FamilyConnectTheme.radiusLg,
                          boxShadow: FamilyConnectTheme.shadowMd,
                        ),
                        child: QrImageView(
                          data: _qrPayload!,
                          size: 220,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceVariant,
                          borderRadius: FamilyConnectTheme.radiusMd,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Code famille',
                                    style: FamilyConnectTheme.caption.copyWith(color: onSurface.withValues(alpha: 0.6)),
                                  ),
                                  Text(
                                    _familleCode!,
                                    style: FamilyConnectTheme.h4.copyWith(color: onSurface, letterSpacing: 2),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(onPressed: _copyCode, icon: const Icon(Icons.copy)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Un nouveau membre peut aussi entrer ce code manuellement lors de son inscription pour rejoindre la famille avec son propre compte.',
                        textAlign: TextAlign.center,
                        style: FamilyConnectTheme.caption.copyWith(color: onSurface.withValues(alpha: 0.5)),
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: _isRegenerating ? null : _regenerate,
                        icon: _isRegenerating
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.refresh),
                        label: const Text('Régénérer le mot de passe lecture seule'),
                      ),
                    ],
                  ),
                ),
    );
  }
}
