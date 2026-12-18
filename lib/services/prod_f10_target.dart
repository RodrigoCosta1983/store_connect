import 'package:flutter/foundation.dart';
import '../firebase/app_environment.dart';

const prodF10Stores = {'yeq1EoG6PNUseAEojwa8', 'MKbZSI6ncHYZAEmFvCv9'};
bool isProdF10WebStore(String storeId) =>
    kIsWeb &&
    AppConfiguration.environment == AppEnvironment.production &&
    prodF10Stores.contains(storeId);
