import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

const f12AFarmaStore = 'MKbZSI6ncHYZAEmFvCv9';
const f12AProdAndroidApp = '1:294766590074:android:f993b08bb3f300b2afe3c3';
const f12AEnabledInCandidate = bool.fromEnvironment('F12_A_ANDROID_FARMA_CANDIDATE');

// Presentation/performance rollout only. This never grants F10 admission.
bool f12AAndroidScope({required String? projectId, required String? appId,
    required String? storeId, required bool isWeb,
    required TargetPlatform platform, required bool candidateEnabled}) =>
  candidateEnabled && !isWeb && platform == TargetPlatform.android &&
  projectId == 'store-connect-app' && appId == f12AProdAndroidApp &&
  storeId == f12AFarmaStore;

bool f12AForStore(String? storeId, {String? projectId}) {
  if (!f12AEnabledInCandidate || kIsWeb ||
      defaultTargetPlatform != TargetPlatform.android || storeId != f12AFarmaStore) return false;
  try {
    final app = Firebase.app();
    if (projectId != null && projectId != app.options.projectId) return false;
    return f12AAndroidScope(projectId: app.options.projectId, appId: app.options.appId,
      storeId: storeId, isWeb: kIsWeb, platform: defaultTargetPlatform,
      candidateEnabled: f12AEnabledInCandidate);
  } on FirebaseException {
    return false;
  }
}
