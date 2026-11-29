const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");
const axios = require("axios");
const crypto = require("crypto");
const { employeeIdCandidates } = require("../utils/employeeId");

const RATE_LIMIT_WINDOW_MS = 5 * 60 * 1000;
const MAX_RESOLVES_PER_WINDOW = 20;

async function enforceRateLimit(db, context) {
    const forwardedFor = String(context.rawRequest?.headers?.["x-forwarded-for"] || "").split(",")[0].trim();
    const clientAddress = forwardedFor || context.rawRequest?.ip || "unknown";
    const addressHash = crypto.createHash("sha256").update(clientAddress).digest("hex");
    const ref = db.collection("rate_limits").doc(`employee_login_${addressHash}`);
    let allowed = false;

    await db.runTransaction(async (transaction) => {
        const snapshot = await transaction.get(ref);
        const now = Date.now();
        const attempts = snapshot.exists
            ? (snapshot.data().attempts || []).filter((time) => now - time < RATE_LIMIT_WINDOW_MS)
            : [];
        if (attempts.length < MAX_RESOLVES_PER_WINDOW) {
            attempts.push(now);
            transaction.set(ref, { attempts }, { merge: true });
            allowed = true;
        }
    });

    if (!allowed) {
        throw new functions.https.HttpsError("resource-exhausted", "Too many login attempts. Try again later.");
    }
}

exports.resolveEmployeeLogin = functions
    .runWith({ secrets: ["SHERIZE_AUTH_API_KEY"] })
    .https.onCall(async (data, context) => {
    const candidates = employeeIdCandidates(data && data.employeeId);
    const password = data && typeof data.password === "string" ? data.password : "";
    if (candidates.length === 0) {
        throw new functions.https.HttpsError("invalid-argument", "Enter a valid Employee ID.");
    }
    if (!password) {
        throw new functions.https.HttpsError("invalid-argument", "Enter your password.");
    }

    const db = admin.firestore();
    await enforceRateLimit(db, context);
    for (const field of ["employeeId", "workerId"]) {
        for (const candidate of candidates) {
            const snapshot = await db.collection("users").where(field, "==", candidate).limit(10).get();
            if (snapshot.empty) continue;

            for (const document of snapshot.docs) {
                try {
                    const userRecord = await admin.auth().getUser(document.id);
                    const loginEmail = String(userRecord.email || "").trim().toLowerCase();
                    if (!loginEmail) continue;

                    const apiKey = String(process.env.SHERIZE_AUTH_API_KEY || "").trim();
                    if (!apiKey) {
                        throw new functions.https.HttpsError(
                            "failed-precondition",
                            "Employee login is not configured. Contact support."
                        );
                    }

                    let passwordResult;
                    try {
                        passwordResult = await axios.post(
                            `https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${apiKey}`,
                            { email: loginEmail, password, returnSecureToken: true },
                            { timeout: 15000 }
                        );
                    } catch (error) {
                        const authCode = String(error.response?.data?.error?.message || "");
                        if ([
                            "EMAIL_NOT_FOUND",
                            "INVALID_PASSWORD",
                            "INVALID_LOGIN_CREDENTIALS",
                            "USER_DISABLED",
                        ].includes(authCode)) {
                            throw new functions.https.HttpsError(
                                "unauthenticated",
                                "Employee ID or password is incorrect."
                            );
                        }
                        if (error.code === "ECONNABORTED") {
                            throw new functions.https.HttpsError(
                                "deadline-exceeded",
                                "Employee login timed out. Try again."
                            );
                        }
                        throw new functions.https.HttpsError(
                            "unavailable",
                            "Unable to verify employee credentials. Try again."
                        );
                    }

                    if (String(passwordResult.data?.localId || "") !== document.id) {
                        throw new functions.https.HttpsError(
                            "unauthenticated",
                            "Employee ID or password is incorrect."
                        );
                    }

                    const customToken = await admin.auth().createCustomToken(document.id);
                    return { customToken };
                } catch (error) {
                    if (error instanceof functions.https.HttpsError) throw error;
                    if (error.code !== "auth/user-not-found") throw error;
                }
            }
        }
    }

    throw new functions.https.HttpsError(
        "unauthenticated",
        "Employee ID or password is incorrect."
    );
});
