/// Read-only hold, evaluated before command reads, leases or remote calls.
/// These immutable identities cannot be released by a UI action or login.
/// Match even if the active Firebase session has changed: a changed context
/// must never turn a protected local row into an automatically processed row.
bool isPreservedHmlSaleAttempt(String storeId, String localId) =>
    storeId == 'F1ediJCWm8kmUKy3vTK1' && const {
      'offline_1795006575264650_9fec3ca23d186a54',
      'offline_1795006616567478_a157754c513cb1f3',
    }.contains(localId);
