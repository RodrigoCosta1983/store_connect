"use strict";
const admin=require("firebase-admin");
const text = (value) => typeof value === "string" ? value.trim().toLowerCase() : "";
function hasCommercialAccess(store) {
  const status = text(store.subscriptionStatus ?? "trial");
  const paid = ["pro", "business"].includes(text(store.subscriptionType));
  if (store.blockedAt != null) return false;
  if (status === "overdue" || (status === "active" && paid)) return true;
  if (status !== "trial" && status !== "active") return false;

  const end = store.trialEndDate;
  if (end instanceof admin.firestore.Timestamp) return end.toMillis() > Date.now();
  if (typeof end !== "string") return false;
  // Match the explicitly zoned ISO dates accepted by the published Rules.
  const iso = end.trim().toUpperCase();
  const match = /^(\d{4})-(\d{2})-(\d{2})T(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d(?:\.\d{1,9})?(Z|[+-](?:(?:0\d|1[0-3]):[0-5]\d|14:00))$/.exec(iso);
  if (!match || match[1] === "0000" || match[4] === "-00:00") return false;
  const calendar = new Date(`${match[1]}-${match[2]}-${match[3]}T00:00:00Z`);
  return Number.isFinite(calendar.valueOf()) && calendar.toISOString().slice(0, 10) === iso.slice(0, 10) &&
    Date.parse(iso) > Date.now();
}
module.exports={hasCommercialAccess};
