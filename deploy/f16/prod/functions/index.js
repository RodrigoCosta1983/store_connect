"use strict";
const admin=require('firebase-admin');
admin.initializeApp();
require('firebase-functions/v2').setGlobalOptions({region:'us-central1'});
const cash=require('./f15/cash/cashDayV1');
exports.getCashDayStateV1=cash.getCashDayStateV1;
exports.recordCashCheckV1=cash.recordCashCheckV1;
exports.getF15AdmissionV1=cash.getF15AdmissionV1;
