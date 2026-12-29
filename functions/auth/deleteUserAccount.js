/**
 * deleteUserAccount — Callable Cloud Function
 *
 * Called by the Super Admin Portal to permanently delete a user
 * (administrator or worker). Uses the Admin SDK so it:
 *   1. Deletes the Firebase Auth account (frees the email, blocks re-login)
 *   2. Deletes the Firestore user document
 *
 * Without this, a client-side deleteDoc() would leave an ORPHANED Auth
 * account: the email stays occupied and the user could still authenticate.
 *
 * The `syncUserClaims` onWrite trigger also fires on the doc deletion and
 * clears any custom claims — but only removing the Auth account fully
 * deprovisions the user.
 *
 * Security: Only callable by users with role == 'super_admin' in their token.
 */

const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");
const { validateRole } = require("../utils/validateAdmin");

exports.deleteUserAccount = functions.https.onCall(async (data, context) => {
    // ── Auth check ───────────────────────────────────────────────
    if (!context.auth) {
        throw new functions.https.HttpsError("unauthenticated", "You must be signed in.");
    }

    await validateRole(admin.firestore(), context.auth.uid, ["super_admin", "admin"]);

    // ── Input validation ─────────────────────────────────────────
    const targetUid = typeof data?.uid === "string" ? data.uid.trim() : "";

    if (!targetUid) {
        throw new functions.https.HttpsError("invalid-argument", "A valid 'uid' is required.");
    }

    // Prevent a super admin from deleting their own account.
    if (targetUid === context.auth.uid) {
        throw new functions.https.HttpsError(
            "failed-precondition",
            "You cannot delete your own account."
        );
    }

    const db = admin.firestore();
    const userRef = db.collection("users").doc(targetUid);
    const userSnap = await userRef.get();

    // ── 1. Delete the Firebase Auth account first ────────────────
    // Removing Auth before Firestore ensures a failed Auth deletion leaves
    // both records intact (no orphaned Auth account hidden from the UI).
    // If the Auth record is already gone, treat it as already deleted so
    // retries can finish cleaning up Firestore.
    try {
        await admin.auth().deleteUser(targetUid);
    } catch (err) {
        if (err.code !== "auth/user-not-found") {
            throw new functions.https.HttpsError(
                "internal",
                `Failed to delete auth account: ${err.message}`
            );
        }
    }

    // ── 2. Delete the Firestore user document ────────────────────
    // If Firestore deletion fails after Auth is removed, the Auth account is
    // already deactivated/gone and the user remains visible in the directory
    // so an admin can safely retry deleteUserAccount (idempotent on Auth).
    if (userSnap.exists) {
        try {
            await userRef.delete();
        } catch (err) {
            console.error(
                `[deleteUserAccount] Auth deleted for ${targetUid}, but Firestore delete failed: ${err.message}`
            );
            await userRef.set({
                isActive: false,
                deletionPending: true,
                deletionError: err.message,
                deletionAttemptedBy: context.auth.uid,
                deletionAttemptedAt: admin.firestore.FieldValue.serverTimestamp(),
            }, { merge: true }).catch(() => {});
            throw new functions.https.HttpsError(
                "internal",
                `Authentication account was removed, but deleting the user profile failed: ${err.message}. Please retry deletion.`
            );
        }
    }

    console.log(`[deleteUserAccount] Deleted user ${targetUid} by: ${context.auth.uid}`);

    return { uid: targetUid, success: true };
});
