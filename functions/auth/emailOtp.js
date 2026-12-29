const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");
const nodemailer = require("nodemailer");
const crypto = require("crypto");

// ─── Setup Nodemailer Transporter ─────────────────────────────
// Credentials come from function-scoped Secret Manager values
// (SMTP_EMAIL / SMTP_PASSWORD).
// Gmail App Passwords are shown by Google as four space-separated groups
// (e.g. "abcd efgh ijkl mnop"). Those display spaces are NOT part of the
// password — leaving them in causes "535-5.7.8 Username and Password not
// accepted". Strip all whitespace so a pasted-with-spaces app password still
// authenticates.
const SMTP_EMAIL = (process.env.SMTP_EMAIL || "").trim();
const SMTP_PASSWORD = (process.env.SMTP_PASSWORD || "").replace(/\s+/g, "");

const mailTransport = nodemailer.createTransport({
    service: "gmail",
    auth: {
        user: SMTP_EMAIL,
        pass: SMTP_PASSWORD,
    },
});

// A helper function to generate a 6-digit number string
function generateOTP() {
    return Math.floor(100000 + Math.random() * 900000).toString();
}

function buildEmailVerificationHtml(otp) {
    const safeOtp = String(otp || "").replace(/[^0-9]/g, "");
    return `<!DOCTYPE html>
<html lang="en" xmlns="http://www.w3.org/1999/xhtml" xmlns:v="urn:schemas-microsoft-com:vml" xmlns:o="urn:schemas-microsoft-com:office:office">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta http-equiv="X-UA-Compatible" content="IE=edge">
    <meta name="x-apple-disable-message-reformatting">
    <meta name="format-detection" content="telephone=no, date=no, address=no, email=no">
    <title>Your Email Verification Code</title>
    <!--[if gte mso 9]>
    <xml>
        <o:OfficeDocumentSettings>
            <o:AllowPNG/>
            <o:PixelsPerInch>96</o:PixelsPerInch>
        </o:OfficeDocumentSettings>
    </xml>
    <![endif]-->
    <style type="text/css">
        body, table, td, a { -webkit-text-size-adjust: 100%; -ms-text-size-adjust: 100%; }
        table, td { mso-table-lspace: 0pt; mso-table-rspace: 0pt; }
        body { margin: 0 !important; padding: 0 !important; width: 100% !important; background-color: #F3F4F6; }
        a[x-apple-data-detectors] { color: inherit !important; text-decoration: none !important; font-size: inherit !important; font-family: inherit !important; font-weight: inherit !important; line-height: inherit !important; }
        @media only screen and (max-width: 600px) {
            .email-wrapper { padding: 16px 10px !important; }
            .email-card { width: 100% !important; max-width: 100% !important; border-radius: 12px !important; }
            .header-cell { padding: 26px 20px !important; }
            .body-cell { padding: 26px 20px !important; }
            .footer-cell { padding: 16px 20px !important; }
            .otp-pill { font-size: 26px !important; letter-spacing: 6px !important; padding: 14px 22px 14px 28px !important; }
        }
    </style>
</head>
<body style="margin: 0; padding: 0; background-color: #F3F4F6; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, Helvetica, sans-serif;">
    <div style="display: none; font-size: 1px; line-height: 1px; max-height: 0px; max-width: 0px; opacity: 0; overflow: hidden; mso-hide: all;">
        Use the following 6-digit code to verify your email address on SheRize BPO. This code expires in 5 minutes.
    </div>
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="width: 100%; background-color: #F3F4F6; margin: 0; padding: 0;">
        <tr>
            <td align="center" class="email-wrapper" style="padding: 32px 16px;">
                <!--[if mso]>
                <table role="presentation" width="560" align="center" cellpadding="0" cellspacing="0" border="0">
                    <tr>
                        <td>
                <![endif]-->
                <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" class="email-card" style="width: 100%; max-width: 560px; margin: 0 auto; background-color: #FFFFFF; border-radius: 14px; overflow: hidden; border: 1px solid #E5E7EB;">
                    <tr>
                        <td align="left" bgcolor="#4F46E5" style="background-color: #4F46E5; background-image: linear-gradient(135deg, #4338CA 0%, #4F46E5 50%, #2563EB 100%); padding: 0;">
                            <!--[if gte mso 9]>
                            <v:rect xmlns:v="urn:schemas-microsoft-com:vml" fill="true" stroke="false" style="width:560px;height:112px;">
                                <v:fill type="gradient" color="#4338CA" color2="#2563EB" angle="135" />
                                <v:textbox inset="0,0,0,0">
                            <![endif]-->
                            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
                                <tr>
                                    <td class="header-cell" style="padding: 30px 32px; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, Helvetica, sans-serif;">
                                        <p style="margin: 0 0 6px; font-size: 12px; line-height: 1.4; font-weight: 700; letter-spacing: 1.2px; color: #E0E7FF;">
                                            SheRize BPO
                                        </p>
                                        <h1 style="margin: 0; font-size: 24px; line-height: 1.25; font-weight: 700; color: #FFFFFF;">
                                            Email Verification
                                        </h1>
                                    </td>
                                </tr>
                            </table>
                            <!--[if gte mso 9]>
                                </v:textbox>
                            </v:rect>
                            <![endif]-->
                        </td>
                    </tr>
                    <tr>
                        <td class="body-cell" style="padding: 32px; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, Helvetica, sans-serif; font-size: 15px; line-height: 1.6; color: #333333;">
                            <p style="margin: 0 0 14px; color: #111827; font-weight: 600;">Hello,</p>
                            <p style="margin: 0 0 24px; color: #374151;">
                                Use the following 6-digit code to verify your email address on SheRize BPO. This code expires in 5 minutes.
                            </p>
                            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin: 0 0 24px;">
                                <tr>
                                    <td align="center" style="padding: 4px 0;">
                                        <!--[if mso]>
                                        <v:roundrect xmlns:v="urn:schemas-microsoft-com:vml" style="height:56px;v-text-anchor:middle;width:220px;" arcsize="18%" stroke="f" fillcolor="#2563EB">
                                            <w:anchorlock/>
                                            <center style="color:#FFFFFF;font-family:Arial,Helvetica,sans-serif;font-size:28px;font-weight:bold;letter-spacing:8px;">${safeOtp}</center>
                                        </v:roundrect>
                                        <![endif]-->
                                        <!--[if !mso]><!-->
                                        <span class="otp-pill" style="display: inline-block; background-color: #2563EB; background-image: linear-gradient(135deg, #4F46E5 0%, #2563EB 100%); color: #FFFFFF; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, Helvetica, sans-serif; font-size: 30px; font-weight: 700; line-height: 1.2; font-variant-numeric: tabular-nums; letter-spacing: 8px; padding: 15px 24px 15px 32px; border-radius: 10px; text-align: center; box-shadow: 0 6px 16px rgba(37, 99, 235, 0.25); mso-hide: all;">
                                            ${safeOtp}
                                        </span>
                                        <!--<![endif]-->
                                    </td>
                                </tr>
                            </table>
                            <p style="margin: 0; font-size: 14px; line-height: 1.6; color: #6B7280;">
                                If you didn't request this code, you can safely ignore this email.
                            </p>
                            <p style="margin: 18px 0 0; font-size: 14px; line-height: 1.6; color: #374151;">
                                Regards,<br>
                                <strong style="color: #111827;">SheRize BPO Team</strong>
                            </p>
                        </td>
                    </tr>
                    <tr>
                        <td class="footer-cell" style="padding: 18px 32px; background-color: #F9FAFB; border-top: 1px solid #E5E7EB; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, Helvetica, sans-serif; font-size: 12px; line-height: 1.5; color: #9CA3AF; text-align: center;">
                            SheRize BPO
                        </td>
                    </tr>
                </table>
                <!--[if mso]>
                        </td>
                    </tr>
                </table>
                <![endif]-->
            </td>
        </tr>
    </table>
</body>
</html>`;
}

const NON_EMPLOYEE_ROLES = new Set([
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

async function assertEmployeeSignupCaller(uid) {
    const db = admin.firestore();
    const [clientSnap, userSnap] = await Promise.all([
        db.collection("clients").doc(uid).get(),
        db.collection("users").doc(uid).get(),
    ]);

    if (clientSnap.exists) {
        throw new functions.https.HttpsError(
            "permission-denied",
            "Client accounts cannot register as employees."
        );
    }

    if (userSnap.exists) {
        const data = userSnap.data() || {};
        const roles = [data.role, ...(Array.isArray(data.roles) ? data.roles : [])]
            .filter(Boolean)
            .map((r) => String(r).trim().toLowerCase());
        if (roles.some((r) => NON_EMPLOYEE_ROLES.has(r))) {
            throw new functions.https.HttpsError(
                "permission-denied",
                "Only employee accounts can use this registration flow."
            );
        }
    }
}

// ═══════════════════════════════════════════════════════════════
// CALLABLE: sendEmailOtp
// ───────────────────────────────────────────────────────────────
exports.sendEmailOtp = functions
    .runWith({ secrets: ["SMTP_EMAIL", "SMTP_PASSWORD"] })
    .https.onCall(async (data, context) => {
        try {
            if (!context.auth) {
                throw new functions.https.HttpsError("unauthenticated", "User must be logged in.");
            }

        const uid = context.auth.uid;
        await assertEmployeeSignupCaller(uid);
        const email = (data.email || "").trim().toLowerCase();

        if (!email || !/^[\w.-]+@([\w-]+\.)+[\w-]{2,4}$/.test(email)) {
            throw new functions.https.HttpsError("invalid-argument", "Valid email required.");
        }

        if (!SMTP_EMAIL || !SMTP_PASSWORD) {
            console.error("sendEmailOtp configuration error: SMTP secrets are unavailable.");
            throw new functions.https.HttpsError(
                "internal",
                "Couldn't send the verification email right now. Please try again in a moment."
            );
        }

        try {
            // Check if the email is already in use by another user
            try {
                const existingUser = await admin.auth().getUserByEmail(email);
                if (existingUser.uid !== uid) {
                    throw new functions.https.HttpsError(
                        "already-exists",
                        "This email is already registered to another phone number. Please use a different email."
                    );
                }
            } catch (error) {
                if (error.code !== "auth/user-not-found") {
                    throw error;
                }
            }

            const otp = generateOTP();
            const otpHash = crypto.createHash("sha256").update(otp).digest("hex");
            const expiresAt = new Date(Date.now() + 5 * 60 * 1000);

            await admin.firestore().collection("email_otps").doc(email).set({
                otpHash: otpHash,
                attempts: 0,
                uid: uid,
                createdAt: admin.firestore.FieldValue.serverTimestamp(),
                expiresAt: expiresAt,
            });

            const mailOptions = {
                from: `"SheRize BPO" <${SMTP_EMAIL}>`,
                to: email,
                subject: "Your Email Verification Code",
                text: `Email Verification\n\nHello,\n\nUse the following 6-digit code to verify your email address on SheRize BPO. This code expires in 5 minutes.\n\n${otp}\n\nIf you didn't request this code, you can safely ignore this email.\n\nRegards,\nSheRize BPO Team`,
                html: buildEmailVerificationHtml(otp),
            };

            await mailTransport.sendMail(mailOptions);
            console.log("sendEmailOtp: OTP email accepted by the provider.");

            return { success: true };
        } catch (err) {
            console.error("sendEmailOtp provider error:", {
                code: err?.code,
                responseCode: err?.responseCode,
                command: err?.command,
            });
            if (err instanceof functions.https.HttpsError) throw err;
            if (err?.code === "EAUTH" || err?.responseCode === 535) {
                console.error("sendEmailOtp configuration error: SMTP authentication was rejected.");
            }
            // Never surface raw SMTP/internal errors (e.g. "Invalid login: 535 …")
            // to the app — they are logged above; the user sees a friendly message.
            throw new functions.https.HttpsError("internal", "Couldn't send the verification email right now. Please try again in a moment.");
        }
        } catch (externalErr) {
            console.error("sendEmailOtp request failed:", { code: externalErr?.code });
            if (externalErr instanceof functions.https.HttpsError) throw externalErr;
            throw new functions.https.HttpsError("internal", "Internal server error");
        }
    });

// ═══════════════════════════════════════════════════════════════
// CALLABLE: verifyEmailOtp
// ───────────────────────────────────────────────────────────────
exports.verifyEmailOtp = functions.https.onCall(async (data, context) => {
    try {
        if (!context.auth) {
            throw new functions.https.HttpsError("unauthenticated", "User must be logged in.");
        }

        const uid = context.auth.uid;
        await assertEmployeeSignupCaller(uid);
        const otp = (data.otp || "").trim();
        const email = (data.email || "").trim().toLowerCase();
        const fullName = (data.fullName || "").trim();
        const password = typeof data.password === "string" ? data.password : "";

        if (!otp || otp.length !== 6) {
            throw new functions.https.HttpsError("invalid-argument", "Valid 6-digit OTP required.");
        }

        if (!email) {
            throw new functions.https.HttpsError("invalid-argument", "Email address is required.");
        }

        if (fullName.length < 2) {
            throw new functions.https.HttpsError("invalid-argument", "A valid full name is required.");
        }

        if (password.length < 6) {
            throw new functions.https.HttpsError("invalid-argument", "Password must be at least 6 characters.");
        }

        try {
            console.log(`verifyEmailOtp: Verifying OTP for uid ${uid} with email ${email}`);

            const docRef = admin.firestore().collection("email_otps").doc(email);
            const docSnap = await docRef.get();

            if (!docSnap.exists) {
                throw new functions.https.HttpsError("not-found", "Invalid or expired OTP.");
            }

            const otpData = docSnap.data();

            const now = new Date();
            const expiresAt = otpData.expiresAt.toDate();
            if (now > expiresAt) {
                await docRef.delete();
                throw new functions.https.HttpsError("failed-precondition", "OTP has expired.");
            }

            if (otpData.attempts >= 5) {
                await docRef.delete();
                throw new functions.https.HttpsError("resource-exhausted", "Too many incorrect attempts. Please request a new OTP.");
            }

            const inputHash = crypto.createHash("sha256").update(otp).digest("hex");

            if (otpData.otpHash !== inputHash) {
                await docRef.update({
                    attempts: admin.firestore.FieldValue.increment(1)
                });
                throw new functions.https.HttpsError("invalid-argument", "Incorrect OTP. Please try again.");
            }

            if (otpData.uid !== uid) {
                throw new functions.https.HttpsError("permission-denied", "OTP mismatch.");
            }

            try {
                // Attach email/password to the already phone-authenticated UID.
                // The password is used only for this Auth update and is never
                // written to Firestore or included in logs.
                await admin.auth().updateUser(uid, {
                    email,
                    password,
                    displayName: fullName,
                    emailVerified: true,
                });
            } catch (error) {
                if (error.code === "auth/email-already-exists") {
                    throw new functions.https.HttpsError(
                        "already-exists",
                        "This email is already registered to another phone number. Please use a different email."
                    );
                }
                throw error;
            }
            
            const userRef = admin.firestore().collection("users").doc(uid);

            await userRef.set(
                {
                    name: fullName,
                    fullName,
                    email,
                    emailVerified: true,
                    accountSetupComplete: true,
                    emailVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
                },
                { merge: true }
            );

            await docRef.delete();

            console.log(`verifyEmailOtp: Successfully verified user ${uid}`);
            return { success: true };
        } catch (err) {
            console.error("verifyEmailOtp error:", err);
            if (err instanceof functions.https.HttpsError) throw err;
            throw new functions.https.HttpsError("internal", err.message || "Verification failed.");
        }
    } catch (externalErr) {
        console.error("verifyEmailOtp external error:", externalErr);
        if (externalErr instanceof functions.https.HttpsError) throw externalErr;
        throw new functions.https.HttpsError("internal", "Internal server error");
    }
});

