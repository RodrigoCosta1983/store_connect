import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../firebase/app_environment.dart';

Future<bool> confirmF15Admission(String storeId) async {
  try {
    final app=Firebase.app(), uid=FirebaseAuth.instanceFor(app:app).currentUser?.uid;
    final project=app.options.projectId;
    if(uid==null||project!=AppConfiguration.environment.projectId||storeId.isEmpty||storeId.contains('/'))return false;
    final result=await FirebaseFunctions.instanceFor(app:app,region:'us-central1').httpsCallable('getF15AdmissionV1').call({'projectId':project,'uid':uid,'storeId':storeId});
    final data=result.data;
    return FirebaseAuth.instanceFor(app:app).currentUser?.uid==uid&&data is Map&&data['enabled']==true&&data['projectId']==project&&data['storeId']==storeId;
  } catch (_) { return false; }
}
