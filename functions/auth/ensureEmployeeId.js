const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");
const { allocateEmployeeId } = require("../utils/employeeId");

exports.ensureEmployeeId = functions.https.onCall(async (_data, context) => {
    if (!context.auth) {
        throw new functions.https.HttpsError("unauthenticated", "You must be signed in.");
    }

    const db = admin.firestore();
    const uid = context.auth.uid;
    const employeeId = await allocateEmployeeId(
        db,
        `user:${uid}`,
        { userRef: db.collection("users").doc(uid) }
    );

    if (!employeeId) {
        throw new functions.https.HttpsError(
            "resource-exhausted",
            "No Employee IDs are currently available. Try again."
        );
    }
    return { employeeId };
});
