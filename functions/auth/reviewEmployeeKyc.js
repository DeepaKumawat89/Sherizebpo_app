const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");
const { allocateEmployeeId } = require("../utils/employeeId");
const { validateRole } = require("../utils/validateAdmin");

const KYC_REVIEW_ROLES = ["admin", "super_admin", "kyc_admin"];
const DECISIONS = new Set(["approved", "rejected", "pending"]);
const NON_WORKER_ROLES = new Set([
    "admin",
    "super_admin",
    "task_review_admin",
    "kyc_admin",
    "payment_admin",
    "support_admin",
    "developer",
    "team_leader",
    "team_lead",
    "client",
]);

function normalizedStatus(data = {}) {
    return String(data.kycStatus || data.kyc_status || "pending").trim().toLowerCase();
}

function employeeIdOf(data = {}) {
    return String(data.employeeId || data.workerId || "").trim();
}

function assertWorker(snapshot) {
    if (!snapshot?.exists) {
        throw new functions.https.HttpsError("not-found", "Employee profile not found.");
    }
    const data = snapshot.data() || {};
    const roles = [data.role, ...(Array.isArray(data.roles) ? data.roles : [])]
        .filter(Boolean)
        .map((role) => String(role).trim().toLowerCase());
    if (roles.some((role) => NON_WORKER_ROLES.has(role))) {
        throw new functions.https.HttpsError("failed-precondition", "KYC review is only available for employees.");
    }
}

function assertExpectedStatus(currentStatus, expectedStatus, decision) {
    // A repeated final decision is idempotent even when the first response was
    // lost. A conflicting concurrent decision must refresh before continuing.
    if (currentStatus === decision) return;
    if (expectedStatus && currentStatus !== expectedStatus) {
        throw new functions.https.HttpsError(
            "aborted",
            `KYC status changed from ${expectedStatus} to ${currentStatus}. Refresh and try again.`
        );
    }
}

exports.reviewEmployeeKyc = functions.https.onCall(async (data, context) => {
    if (!context.auth) {
        throw new functions.https.HttpsError("unauthenticated", "Authentication required.");
    }

    const userId = String(data?.userId || "").trim();
    const decision = String(data?.decision || "").trim().toLowerCase();
    const expectedStatus = String(data?.expectedStatus || "").trim().toLowerCase();
    if (!userId || !DECISIONS.has(decision)) {
        throw new functions.https.HttpsError(
            "invalid-argument",
            "An employee and a valid KYC decision are required."
        );
    }

    const db = admin.firestore();
    const reviewer = await validateRole(db, context.auth.uid, KYC_REVIEW_ROLES);
    if (reviewer.isActive === false) {
        throw new functions.https.HttpsError("permission-denied", "This reviewer account is inactive.");
    }

    const userRef = db.collection("users").doc(userId);
    const reviewedAt = admin.firestore.FieldValue.serverTimestamp();

    if (decision === "approved") {
        const employeeId = await allocateEmployeeId(
            db,
            `user:${userId}`,
            {
                userRef,
                validateUser: (snapshot) => {
                    assertWorker(snapshot);
                    const currentStatus = normalizedStatus(snapshot.data());
                    assertExpectedStatus(currentStatus, expectedStatus, decision);
                },
                userUpdate: (snapshot) => {
                    const currentStatus = normalizedStatus(snapshot.data());
                    if (currentStatus === "approved") return null;
                    return {
                        kycStatus: "approved",
                        kycReviewedAt: reviewedAt,
                        kycReviewedBy: context.auth.uid,
                    };
                },
            }
        );

        if (!employeeId) {
            throw new functions.https.HttpsError(
                "resource-exhausted",
                "No Employee IDs are currently available. Try again."
            );
        }
        return { success: true, status: "approved", employeeId };
    }

    const result = await db.runTransaction(async (transaction) => {
        const snapshot = await transaction.get(userRef);
        assertWorker(snapshot);
        const profile = snapshot.data() || {};
        const currentStatus = normalizedStatus(profile);
        assertExpectedStatus(currentStatus, expectedStatus, decision);

        if (currentStatus !== decision) {
            transaction.update(userRef, decision === "rejected"
                ? {
                    kycStatus: "rejected",
                    kycReviewedAt: reviewedAt,
                    kycReviewedBy: context.auth.uid,
                }
                : { kycStatus: "pending" });
        }

        return { employeeId: employeeIdOf(profile) };
    });

    return { success: true, status: decision, employeeId: result.employeeId || null };
});
