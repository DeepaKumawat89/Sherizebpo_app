const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");
const { allocateEmployeeId } = require("../utils/employeeId");

exports.ensureEmployeeId = functions.https.onCall(async (_data, context) => {
    if (!context.auth) {
        throw new functions.https.HttpsError("unauthenticated", "You must be signed in.");
    }

    const db = admin.firestore();
    const uid = context.auth.uid;
    const userRef = db.collection("users").doc(uid);
    const userSnapshot = await userRef.get();
    if (!userSnapshot.exists) {
        // Older Employee Portal builds call this immediately after phone auth,
        // before their first users/{uid} write. Keep that registration flow
        // non-blocking while withholding an ID until KYC is approved.
        return { employeeId: null, pending: true };
    }

    const profile = userSnapshot.data() || {};
    const kycStatus = String(profile.kycStatus || profile.kyc_status || "pending")
        .trim()
        .toLowerCase();
    if (!["approved", "verified"].includes(kycStatus)) {
        return { employeeId: null, pending: true };
    }

    const employeeId = await allocateEmployeeId(
        db,
        `user:${uid}`,
        {
            userRef,
            validateUser: (snapshot) => {
                const current = snapshot?.data() || {};
                const currentStatus = String(current.kycStatus || current.kyc_status || "pending")
                    .trim()
                    .toLowerCase();
                if (!["approved", "verified"].includes(currentStatus)) {
                    throw new functions.https.HttpsError(
                        "failed-precondition",
                        "KYC approval is required before an Employee ID can be issued."
                    );
                }
            },
        }
    );

    if (!employeeId) {
        throw new functions.https.HttpsError(
            "resource-exhausted",
            "No Employee IDs are currently available. Try again."
        );
    }
    return { employeeId, pending: false };
});
