"use strict";
const admin = require("../functions/node_modules/firebase-admin");
const PROJECT = "store-connect-hml";
const STORE = "F1ediJCWm8kmUKy3vTK1";
const mode = process.argv[2], apply = process.argv.includes("--apply");
if (!["read", "disable", "enable"].includes(mode)) throw new Error("usage: read|disable|enable [--apply]");
if (process.env.GCLOUD_PROJECT && process.env.GCLOUD_PROJECT !== PROJECT || process.env.FIRESTORE_EMULATOR_HOST) throw new Error("explicit-hml-required");
process.env.GCLOUD_PROJECT = PROJECT;
const app = admin.initializeApp({projectId: PROJECT}), db = admin.firestore(app), ref = db.collection("f15Admission").doc(STORE);
async function main() {
  const first = await ref.get();
  if (!first.exists) throw new Error("f15-admission-missing");
  const d = first.data();
  if (d.projectId !== PROJECT || d.storeId !== STORE || d.schemaVersion !== 1 || typeof d.enabled !== "boolean") throw new Error("f15-contract-invalid");
  if (mode === "read" || !apply) return console.log(JSON.stringify({mode, apply, projectId: PROJECT, storeId: STORE, data: d}));
  const next = mode === "enable", expected = !next;
  if (d.enabled !== expected) throw new Error(`unexpected-state:${d.enabled}`);
  await db.runTransaction(async tx => {
    const snap = await tx.get(ref), current = snap.data();
    if (!snap.exists || current.projectId !== PROJECT || current.storeId !== STORE || current.schemaVersion !== 1 || current.enabled !== expected) throw new Error("precondition-conflict");
    tx.update(ref, {enabled: next});
  }, {maxAttempts: 1});
  console.log(JSON.stringify({mode, apply, projectId: PROJECT, storeId: STORE, enabled: (await ref.get()).data().enabled}));
}
main().catch(e => { console.error(e.message); process.exitCode = 1; }).finally(() => app.delete());
