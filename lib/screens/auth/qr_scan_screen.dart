import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../services/api_service.dart';

/// Scan d'un QR code d'invitation (généré par InviteScreen) pour se connecter
/// directement en lecture seule, sans passer par le formulaire de login.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final MobileScannerController _controller = MobileScannerController();
  bool _isProcessing = false;
  DateTime? _lastErrorAt;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isProcessing) return;
    // Le scanner rappelle onDetect à chaque frame tant que le QR reste dans le
    // cadre : on évite de spammer les erreurs pour le même QR invalide.
    if (_lastErrorAt != null && DateTime.now().difference(_lastErrorAt!) < const Duration(seconds: 3)) return;

    final rawValue = capture.barcodes.firstOrNull?.rawValue?.trim();
    if (rawValue == null || rawValue.isEmpty) return;

    final uri = Uri.tryParse(rawValue);
    if (uri == null || uri.scheme.toLowerCase() != 'mambuudu' || uri.host.toLowerCase() != 'join') {
      _showError('QR code invalide : "$rawValue"');
      return;
    }

    final code = uri.queryParameters['code'];
    final username = uri.queryParameters['u'];
    final password = uri.queryParameters['p'];
    if (code == null || username == null || password == null) {
      _showError('QR code incomplet : "$rawValue"');
      return;
    }

    setState(() => _isProcessing = true);
    await _controller.stop();

    final error = await ApiService.login(familleCode: code, password: password, username: username);
    if (!mounted) return;

    if (error != null) {
      setState(() => _isProcessing = false);
      _showError(error);
      await _controller.start();
      return;
    }

    Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
  }

  void _showError(String message) {
    _lastErrorAt = DateTime.now();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red, duration: const Duration(seconds: 4)),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Scanner un QR code'),
        actions: [
          IconButton(
            onPressed: () => _controller.toggleTorch(),
            icon: const Icon(Icons.flash_on),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          if (_isProcessing)
            Container(
              color: Colors.black.withValues(alpha: 0.6),
              child: const Center(child: CircularProgressIndicator(color: Colors.white)),
            ),
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: const Text(
              'Placez le QR code d\'invitation dans le cadre',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }
}
