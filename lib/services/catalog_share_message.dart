import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_plus/share_plus.dart';

import '../firebase/app_environment.dart';

/// Preserve the existing public slug/token route and select the current host.
Uri catalogShareUri(String value) {
  final uri = Uri.tryParse(value.trim());
  const hosts = {
    'app.storeconnect.com.br', 'store-connect-app.web.app',
    'store-connect-app.firebaseapp.com', 'store-connect-hml.web.app',
    'store-connect-hml.firebaseapp.com',
  };
  final segments = uri?.pathSegments ?? const <String>[];
  if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty ||
      uri.hasPort || !hosts.contains(uri.host) || segments.length != 3 ||
      !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(segments[0]) ||
      segments[1] != 'catalogo' ||
      !RegExp(r'^[A-Za-z0-9_-]{32,256}$').hasMatch(segments[2])) {
    throw const FormatException('Link de catálogo inválido.');
  }
  return Uri.parse(AppConfiguration.environment.publicBaseUrl).replace(pathSegments: segments);
}

Future<ShareParams> catalogShareParams({required String storeId, required String publicUrl}) async {
  if (AppConfiguration.environment != AppEnvironment.hml) {
    return ShareParams(text: 'Confira este catálogo:\n\n$publicUrl');
  }
  final uri = catalogShareUri(publicUrl);
  final snapshot = await FirebaseFirestore.instance.collection('stores').doc(storeId).get();
  final store = snapshot.data();
  if (store == null) throw StateError('Loja indisponível.');
  String name = '';
  for (final key in ['name', 'storeName']) {
    final value = store[key];
    if (value is String && value.trim().isNotEmpty) {
      name = value.replaceAll(RegExp(r'\s+'), ' ').trim();
      break;
    }
  }
  if (name.isEmpty) name = 'Loja';
  if (name.length > 160) name = name.substring(0, 160);
  final messageName = name.replaceAll(RegExp(r'[*_~`\r\n]'), '').trim();
  return ShareParams(
    subject: '$name — Catálogo oficial',
    text: '*$messageName — Catálogo oficial*\n\n'
        'Confira nossos produtos e novidades:\n\n'
        '$uri',
  );
}
