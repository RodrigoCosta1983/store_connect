import 'package:firebase_app_check/firebase_app_check.dart';
import 'app_environment.dart';

// Profile builds also use attestation; only a debug build may use debug tokens.
AndroidAppCheckProvider androidAppCheckProvider({required bool debugBuild,
  AppEnvironment? environment, String? flavor, String? projectId,
  bool hmlDebugRequested = false}) {
  if (hmlDebugRequested) {
    if (environment != AppEnvironment.hml || flavor != 'hml' ||
        projectId != AppEnvironment.hml.projectId) {
      throw StateError('HML App Check provider requires the HML identity and flavor.');
    }
    // No token is embedded. Registration of the device-generated debug secret
    // remains a separate, authorized HML administrative operation.
    return const AndroidDebugProvider();
  }
  return debugBuild ? const AndroidDebugProvider() : const AndroidPlayIntegrityProvider();
}
