import 'package:flutter/foundation.dart';
import '../firebase/app_environment.dart';
const prodF10Stores = {'yeq1EoG6PNUseAEojwa8', 'MKbZSI6ncHYZAEmFvCv9'};
bool isProdF10WebStore(String storeId) => kIsWeb && AppConfiguration.environment == AppEnvironment.production && prodF10Stores.contains(storeId);

// Candidate routes remain server-authorized; this flag grants no commercial permission.
bool get isF10AndroidCandidate => !kIsWeb && defaultTargetPlatform == TargetPlatform.android &&
    const bool.fromEnvironment('F10_ANDROID_ONLINE_CANDIDATE', defaultValue: false);
bool isF10OnlineStore(String storeId) => isProdF10WebStore(storeId) || isF10AndroidCandidate &&
    (AppConfiguration.environment == AppEnvironment.hml ||
     AppConfiguration.environment == AppEnvironment.production && prodF10Stores.contains(storeId));
void requireAndroidF10Admission(Map<String,dynamic> response) {
  if (isF10AndroidCandidate && response['platform'] != 'android-online') {
    throw StateError('F10 Android online ainda não admitido. Nenhuma operação enviada.');
  }
}
