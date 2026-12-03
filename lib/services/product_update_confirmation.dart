import 'dart:convert';

class ProductUpdateUnconfirmed implements Exception {
  final String requestId;
  const ProductUpdateUnconfirmed(this.requestId);
}

/// Only the initial call may write. An ambiguous reply gets ONE read-only
/// receipt query on the same endpoint, with the exact frozen command.
/// A manual Save retry still uses the dialog's original requestId.
Future<void> confirmSimpleProductUpdate(Map<String,dynamic> payload,
    Future<Map<String,dynamic>> Function(Map<String,dynamic>) invoke,
    {required bool Function(Object error) isUncertain}) async {
  final frozen=Map<String,dynamic>.from(jsonDecode(jsonEncode(payload)) as Map);
  bool confirmed(Map<String,dynamic> r)=>r['success']==true&&r['productId']==frozen['productId'];
  var invalidReply=false;
  try {
    final reply=await invoke(Map<String,dynamic>.from(jsonDecode(jsonEncode(frozen)) as Map));
    if(confirmed(reply))return;
    invalidReply=true;
  } catch(e) {
    if(!isUncertain(e))rethrow;
  }
  // Invalid replies and uncertain transport errors cannot be reported as saved.
  // Never infer definitive absence or generate another requestId from a query.
  try {
    final reply=await invoke({...Map<String,dynamic>.from(jsonDecode(jsonEncode(frozen)) as Map),'queryOnly':true});
    if(confirmed(reply))return;
  } catch(_) { /* preserve the original identity and report unknown */ }
  if(invalidReply||frozen['requestId'] is String)throw ProductUpdateUnconfirmed(frozen['requestId'] as String);
  throw const ProductUpdateUnconfirmed('');
}
