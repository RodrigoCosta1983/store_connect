import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../firebase/app_environment.dart';
import 'hml_probe_controller.dart';

bool hmlProbeRootEnabled({required bool web, required bool android}) =>
    !web && android;

void requireHmlProbeContext({
  required AppEnvironment environment,
  required String? flavor,
  required String? projectId,
  required String? appId,
  required bool web,
  required bool android,
}) {
  if (web ||
      !android ||
      environment != AppEnvironment.hml ||
      flavor != 'hml' ||
      projectId != 'store-connect-hml' ||
      appId != '1:324469869942:android:4482c313ccd8c0e9ae7e57') {
    throw StateError('Prova disponível somente no aplicativo Android HML.');
  }
}

HmlProbeController createHmlProbeController() {
  final app = Firebase.app();
  void check() => requireHmlProbeContext(
    environment: AppConfiguration.environment,
    flavor: appFlavor,
    projectId: app.options.projectId,
    appId: app.options.appId,
    web: kIsWeb,
    android: defaultTargetPlatform == TargetPlatform.android,
  );
  check();
  final auth = FirebaseAuth.instanceFor(app: app);
  return HmlProbeController(
    authenticated: () => auth.currentUser != null,
    invoke: () async {
      check();
      final user = auth.currentUser;
      if (user == null) {
        throw const HmlProbeFailure('unauthenticated', stage: 'auth');
      }
      try {
        final response =
            await FirebaseFunctions.instanceFor(app: app, region: 'us-central1')
                .httpsCallable(
                  'hmlAppCheckReadProbeV1',
                  options: HttpsCallableOptions(
                    timeout: const Duration(seconds: 20),
                  ),
                )
                .call(<String, dynamic>{});
        check();
        if (auth.currentUser?.uid != user.uid) {
          throw const HmlProbeFailure('unauthenticated', stage: 'auth');
        }
        return response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
      } on FirebaseFunctionsException catch (e) {
        // Never display/log message, details, headers, credentials or request IDs.
        const stages = {'auth', 'app-check', 'context', 'request'};
        final candidate = e.details is Map ? (e.details as Map)['stage'] : null;
        throw HmlProbeFailure(
          e.code,
          stage: stages.contains(candidate) ? candidate as String : null,
        );
      }
    },
  );
}
