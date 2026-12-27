import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mam_buudu/services/biometric_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object> _session(String userId, {bool viewonly = false}) => {
  'api_token': 'jeton-$userId',
  'api_user_id': userId,
  'api_is_viewonly': viewonly,
};

Future<String?> _compteGarde() async {
  final brut = await const FlutterSecureStorage().read(key: 'biometric_session');
  return brut == null ? null : (jsonDecode(brut) as Map)['api_user_id'] as String;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> connecter(Map<String, Object> session) async {
    final prefs = await SharedPreferences.getInstance();
    for (final cle in ['api_token', 'api_user_id', 'api_is_viewonly']) {
      await prefs.remove(cle);
    }
    for (final MapEntry(:key, :value) in session.entries) {
      value is bool ? await prefs.setBool(key, value) : await prefs.setString(key, '$value');
    }
  }

  setUp(() {
    SharedPreferences.setMockInitialValues(_session('awa'));
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('rien n\'est gardé tant que l\'empreinte n\'est pas activée', () async {
    await BiometricService.memoriserSession();
    expect(await _compteGarde(), isNull);
  });

  test('activer garde la session, désactiver l\'efface', () async {
    await BiometricService.setEnabled(true);
    expect(await _compteGarde(), 'awa');
    await BiometricService.setEnabled(false);
    expect(await _compteGarde(), isNull);
  });

  test('la session gardée survit à la déconnexion', () async {
    await BiometricService.setEnabled(true);
    await connecter({});
    await BiometricService.apresConnexion();
    expect(await BiometricService.isEnabled(), isTrue);
    expect(await _compteGarde(), 'awa');
  });

  test('un autre compte sur le même téléphone désactive l\'empreinte', () async {
    await BiometricService.setEnabled(true);
    await connecter(_session('issa'));
    await BiometricService.apresConnexion();
    expect(await BiometricService.isEnabled(), isFalse);
    expect(await _compteGarde(), isNull);
  });

  test('la consultation par QR code ne touche pas à la session gardée', () async {
    await BiometricService.setEnabled(true);
    await connecter(_session('viewonly', viewonly: true));
    await BiometricService.apresConnexion();
    expect(await _compteGarde(), 'awa');
  });
}
