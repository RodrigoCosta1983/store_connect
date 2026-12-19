import 'prod_f10_target.dart' show prodF10Stores;

// Local availability only. Auth, store binding and server permissions still apply.
bool productLabelScopeAllowed(String projectId, String storeId) =>
    storeId.isNotEmpty &&
    (projectId == 'store-connect-hml' ||
        projectId == 'store-connect-app' && prodF10Stores.contains(storeId));

bool productLabelAvailability({
  required String projectId,
  required String storeId,
  required bool web,
  bool android = false,
}) =>
    productLabelScopeAllowed(projectId, storeId) &&
    (projectId == 'store-connect-hml' || web || android);
