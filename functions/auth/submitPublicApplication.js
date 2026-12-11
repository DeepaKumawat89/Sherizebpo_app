/**
 * submitPublicApplication — Shared Callable Cloud Function
 *
 * Handles job application submission for both the Sherize Employee Portal and
 * the Sherize Flutter app (authenticated applicants and public visitors), while
 * preserving compatibility with legacy app versions that submit without a
 * resume upload.
 *
 * Actions:
 *   - "submit" (default): Validates job, deadline, candidate details, resume
 *     ownership & file requirements, atomically saves the application with its
 *     private Storage resume path, and sends the confirmation email.
 *   - "retryEmail": Email-only retry when confirmation email delivery failed.
 *   - "cleanupUpload": Deletes an unlinked temporary upload when a client-side
 *     submission fails or is cancelled.
 */
const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");
const nodemailer = require("nodemailer");
const crypto = require("crypto");
const { Buffer } = require("buffer");
const { renderApplicationConfirmationEmail } = require("../templates/applicationConfirmationTemplate");
const { renderHrApplicationNotificationEmail } = require("../templates/hrApplicationNotificationTemplate");

const REGION = "us-central1";
const HR_NOTIFICATION_EMAIL = "hr@sherize.in";
const MAX_RESUME_BYTES = 5 * 1024 * 1024; // 5 MB
const EMAIL_SEND_LOCK_TTL_MS = 60 * 1000;
const RECRUITMENT_SMTP_SECRETS = [
    "APPLICATION_SMTP_HOST",
    "APPLICATION_SMTP_PORT",
    "APPLICATION_SMTP_USER",
    "APPLICATION_SMTP_PASSWORD",
    "APPLICATION_SMTP_FROM",
];

const ALLOWED_RESUME_EXTENSIONS = {
    ".pdf": ["application/pdf"],
    ".doc": ["application/msword"],
    ".docx": ["application/vnd.openxmlformats-officedocument.wordprocessingml.document"],
};

const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const PHONE_PATTERN = /^[6-9]\d{9}$/;
const SAFE_TOKEN_PATTERN = /^[a-zA-Z0-9_-]{16,128}$/;

function getStorageBucket() {
    let firebaseConfigBucket;
    try {
        firebaseConfigBucket = JSON.parse(process.env.FIREBASE_CONFIG || "{}").storageBucket || "";
    } catch {
        firebaseConfigBucket = "";
    }
    const bucketName = firebaseConfigBucket || process.env.STORAGE_BUCKET || "sherize-bpo.firebasestorage.app";
    return admin.storage().bucket(bucketName);
}

function sha256(value) {
    return crypto.createHash("sha256").update(String(value)).digest("hex");
}

function timingSafeEqualStrings(a, b) {
    const left = Buffer.from(String(a || ""), "utf8");
    const right = Buffer.from(String(b || ""), "utf8");
    if (left.length === 0 || left.length !== right.length) return false;
    return crypto.timingSafeEqual(left, right);
}

function normalizePhone(raw) {
    return String(raw || "")
        .replace(/[^0-9]/g, "")
        .replace(/^0+/, "")
        .replace(/^91(?=\d{10}$)/, "");
}

function todayIstDateString() {
    return new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Kolkata" }).format(new Date());
}

function isDeadlineExpired(jobData = {}) {
    const todayIst = todayIstDateString();
    const lastDate = typeof jobData.lastDate === "string" ? jobData.lastDate.trim() : "";
    if (lastDate && /^\d{4}-\d{2}-\d{2}$/.test(lastDate) && lastDate < todayIst) {
        return true;
    }

    const rawDeadline = jobData.applicationDeadline ?? jobData.deadline;
    if (!rawDeadline) return false;

    if (typeof rawDeadline.toDate === "function") {
        return rawDeadline.toDate().getTime() < Date.now();
    }
    if (typeof rawDeadline === "string") {
        const trimmed = rawDeadline.trim();
        if (/^\d{4}-\d{2}-\d{2}$/.test(trimmed)) {
            return trimmed < todayIst;
        }
        const parsed = Date.parse(trimmed);
        return Number.isFinite(parsed) && parsed < Date.now();
    }
    if (typeof rawDeadline === "number") {
        return rawDeadline < Date.now();
    }
    return false;
}

function getExtension(pathOrName) {
    const clean = String(pathOrName || "").trim().toLowerCase();
    const dotIndex = clean.lastIndexOf(".");
    return dotIndex >= 0 ? clean.slice(dotIndex) : "";
}

function validateResumePathFormat(resumePath, { uid, jobId, submissionId }) {
    if (!resumePath || typeof resumePath !== "string") return false;
    if (
        resumePath.length > 512 ||
        resumePath.startsWith("/") ||
        resumePath.includes("..") ||
        resumePath.includes("\\") ||
        resumePath.includes("//") ||
        resumePath.includes("?") ||
        resumePath.includes("#") ||
        /^https?:\/\//i.test(resumePath)
    ) {
        return false;
    }

    const expectedPrefix = uid
        ? `job_resumes/users/${uid}/${jobId}/${submissionId}/`
        : `job_resumes/public/${jobId}/${submissionId}/`;

    if (!resumePath.startsWith(expectedPrefix)) return false;

    const fileName = resumePath.slice(expectedPrefix.length);
    if (!fileName || fileName.includes("/")) return false;

    const ext = getExtension(fileName);
    return Object.prototype.hasOwnProperty.call(ALLOWED_RESUME_EXTENSIONS, ext);
}

function hasValidMagicBytes(ext, buffer) {
    if (!Buffer.isBuffer(buffer) || buffer.length === 0) return false;

    if (ext === ".pdf") {
        return buffer.subarray(0, 5).toString("ascii") === "%PDF-";
    }
    if (ext === ".docx") {
        return buffer.length >= 4 && buffer[0] === 0x50 && buffer[1] === 0x4b;
    }
    if (ext === ".doc") {
        const isOle2 =
            buffer.length >= 8 &&
            buffer[0] === 0xd0 &&
            buffer[1] === 0xcf &&
            buffer[2] === 0x11 &&
            buffer[3] === 0xe0 &&
            buffer[4] === 0xa1 &&
            buffer[5] === 0xb1 &&
            buffer[6] === 0x1a &&
            buffer[7] === 0xe1;
        const ascii = buffer.toString("ascii");
        const isRtf = ascii.startsWith("{\\rtf");
        const isXml = ascii.startsWith("<?xml");
        const isLegacyWord =
            buffer.length >= 2 &&
            ((buffer[0] === 0xdb && buffer[1] === 0xa5) ||
                (buffer[0] === 0x31 && buffer[1] === 0xbe) ||
                (buffer[0] === 0xfe && buffer[1] === 0x37));
        return isOle2 || isRtf || isXml || isLegacyWord;
    }
    return false;
}

async function safeDeleteOwnedUpload({ db, bucket, resumePath, uid, jobId, submissionId, uploadToken }) {
    if (!resumePath || !uploadToken) return false;
    if (!validateResumePathFormat(resumePath, { uid, jobId, submissionId })) return false;

    try {
        const linked = await db
            .collection("job_applications")
            .where("resumePath", "==", resumePath)
            .limit(1)
            .get();
        if (!linked.empty) return false;

        const file = bucket.file(resumePath);
        const [metadata] = await file.getMetadata();
        const custom = metadata.metadata || {};

        if (!timingSafeEqualStrings(custom.uploadToken, uploadToken)) return false;
        if (custom.jobId !== jobId || custom.submissionId !== submissionId) return false;
        if (uid && custom.ownerUid !== uid) return false;

        await file.delete({ ignoreNotFound: true });
        return true;
    } catch {
        return false;
    }
}

async function verifyOwnedStorageResume({ bucket, resumePath, uid, jobId, submissionId, uploadToken }) {
    if (!validateResumePathFormat(resumePath, { uid, jobId, submissionId })) {
        throw new functions.https.HttpsError("invalid-argument", "Invalid resume storage path.");
    }

    const file = bucket.file(resumePath);
    let metadata;
    try {
        [metadata] = await file.getMetadata();
    } catch (error) {
        if (error?.code === 404) {
            throw new functions.https.HttpsError(
                "failed-precondition",
                "Uploaded resume was not found. Please upload your resume again."
            );
        }
        console.error("submitPublicApplication storage metadata error:", { code: error?.code });
        throw new functions.https.HttpsError(
            "unavailable",
            "Could not verify uploaded resume. Please try again."
        );
    }

    const custom = metadata.metadata || {};
    const ownershipValid =
        timingSafeEqualStrings(custom.uploadToken, uploadToken) &&
        custom.jobId === jobId &&
        custom.submissionId === submissionId &&
        (!uid || custom.ownerUid === uid);

    if (!ownershipValid) {
        throw new functions.https.HttpsError(
            "permission-denied",
            "Resume ownership could not be verified."
        );
    }

    const ext = getExtension(resumePath);
    const allowedMimes = ALLOWED_RESUME_EXTENSIONS[ext] || [];
    const fileSize = Number(metadata.size || 0);
    const contentType = String(metadata.contentType || "").toLowerCase();

    if (!Number.isFinite(fileSize) || fileSize <= 0 || fileSize > MAX_RESUME_BYTES) {
        return { valid: false, reason: "Resume file must be non-empty and 5 MB or smaller." };
    }
    if (!allowedMimes.includes(contentType)) {
        return { valid: false, reason: "Resume must be a PDF, DOC, or DOCX file." };
    }

    if (typeof file.download === "function") {
        const [header] = await file.download({ start: 0, end: 15 });
        if (!hasValidMagicBytes(ext, header)) {
            return { valid: false, reason: "The uploaded file is not a valid PDF, DOC, or DOCX document." };
        }
    }

    return {
        valid: true,
        size: fileSize,
        contentType,
        fileName: resumePath.split("/").pop() || "resume",
    };
}

function resolveRecruitmentFromAddress(configuredFrom) {
    const trimmed = String(configuredFrom || "").trim();
    if (trimmed.toLowerCase().includes(HR_NOTIFICATION_EMAIL)) {
        return trimmed;
    }
    return HR_NOTIFICATION_EMAIL;
}

function createRecruitmentTransporter() {
    const host = (process.env.APPLICATION_SMTP_HOST || "").trim();
    const port = Number((process.env.APPLICATION_SMTP_PORT || "587").trim()) || 587;
    const user = (process.env.APPLICATION_SMTP_USER || "").trim();
    const rawPass = process.env.APPLICATION_SMTP_PASSWORD || "";
    const pass = host.toLowerCase().includes("gmail")
        ? rawPass.replace(/\s+/g, "")
        : rawPass.trim();
    const from = resolveRecruitmentFromAddress(process.env.APPLICATION_SMTP_FROM);

    if (!host || !port || !user || !pass || !from) {
        return { error: "Recruitment email service is not configured." };
    }

    const transporter = nodemailer.createTransport({
        host,
        port,
        secure: port === 465,
        auth: { user, pass },
    });

    return { transporter, from };
}

async function resolveCompanyName(db, jobData = {}) {
    const direct = typeof jobData.companyName === "string" ? jobData.companyName.trim() : "";
    if (direct) return direct;

    try {
        const settingsSnap = await db.collection("platform_settings").doc("main").get();
        const configured = settingsSnap.exists ? String(settingsSnap.data()?.companyName || "").trim() : "";
        if (configured) return configured;
    } catch {
        // Fallback to default company branding.
    }
    return "Sherize";
}

async function deliverConfirmationEmail({ db, applicationRef, retryTokenToPersist = null, transportResult = null }) {
    const claimResult = await db.runTransaction(async (txn) => {
        const snap = await txn.get(applicationRef);
        if (!snap.exists) {
            throw new functions.https.HttpsError("not-found", "Application not found.");
        }
        const app = snap.data() || {};
        const emailState = app.confirmationEmail || {};
        const to = String(app.applicantEmail || emailState.to || "").trim().toLowerCase();

        if (!to) {
            return { action: "skipped", app, to: "" };
        }
        if (emailState.status === "sent") {
            return { action: "already_sent", app, to };
        }

        const lastAttemptMs = emailState.lastAttemptAt && typeof emailState.lastAttemptAt.toMillis === "function"
            ? emailState.lastAttemptAt.toMillis()
            : 0;
        if (emailState.status === "sending" && lastAttemptMs && Date.now() - lastAttemptMs < EMAIL_SEND_LOCK_TTL_MS) {
            return { action: "in_flight", app, to };
        }

        const updatePayload = {
            "confirmationEmail.status": "sending",
            "confirmationEmail.to": to,
            "confirmationEmail.attempts": admin.firestore.FieldValue.increment(1),
            "confirmationEmail.lastAttemptAt": admin.firestore.FieldValue.serverTimestamp(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        };
        if (retryTokenToPersist) {
            updatePayload.emailRetryTokenHash = sha256(retryTokenToPersist);
        }
        txn.update(applicationRef, updatePayload);
        return { action: "send", app, to };
    });

    if (claimResult.action === "already_sent") {
        return { emailStatus: "sent", alreadySent: true };
    }
    if (claimResult.action === "skipped") {
        return { emailStatus: "skipped" };
    }
    if (claimResult.action === "in_flight") {
        return { emailStatus: "pending" };
    }

    const { app, to } = claimResult;
    const { transporter, from, error: configError } = transportResult || createRecruitmentTransporter();

    if (configError || !transporter) {
        console.error("submitPublicApplication recruitment SMTP config missing.");
        await applicationRef.update({
            "confirmationEmail.status": "failed",
            "confirmationEmail.lastError": configError || "Recruitment email service is not configured.",
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }).catch(() => {});
        return {
            emailStatus: "failed",
            emailError: "Your application was received, but we couldn't send the confirmation email yet.",
        };
    }

    const rendered = renderApplicationConfirmationEmail({
        candidateName: app.applicantName,
        jobTitle: app.jobTitle,
        companyName: app.companyName || "Sherize",
    });

    try {
        const info = await transporter.sendMail({
            from,
            to,
            replyTo: HR_NOTIFICATION_EMAIL,
            subject: rendered.subject,
            text: rendered.text,
            html: rendered.html,
        });

        await applicationRef.update({
            "confirmationEmail.status": "sent",
            "confirmationEmail.sentAt": admin.firestore.FieldValue.serverTimestamp(),
            "confirmationEmail.lastError": null,
            "confirmationEmail.messageId": info?.messageId || null,
            emailRetryTokenHash: admin.firestore.FieldValue.delete(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }).catch(() => {});

        return { emailStatus: "sent" };
    } catch (err) {
        console.error("submitPublicApplication confirmation email error:", {
            code: err?.code,
            responseCode: err?.responseCode,
            command: err?.command,
        });
        await applicationRef.update({
            "confirmationEmail.status": "failed",
            "confirmationEmail.lastError": "Email delivery failed. Please retry.",
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }).catch(() => {});

        return {
            emailStatus: "failed",
            emailError: "Your application was received, but we couldn't send the confirmation email yet.",
        };
    }
}

async function deliverHrNotificationEmail({ db, applicationRef, applicationId, transportResult = null }) {
    const claimResult = await db.runTransaction(async (txn) => {
        const snap = await txn.get(applicationRef);
        if (!snap.exists) {
            throw new functions.https.HttpsError("not-found", "Application not found.");
        }
        const app = snap.data() || {};
        const hrState = app.hrNotificationEmail || {};

        if (hrState.status === "sent") {
            return { action: "already_sent", app };
        }

        const lastAttemptMs = hrState.lastAttemptAt && typeof hrState.lastAttemptAt.toMillis === "function"
            ? hrState.lastAttemptAt.toMillis()
            : 0;
        if (hrState.status === "sending" && lastAttemptMs && Date.now() - lastAttemptMs < EMAIL_SEND_LOCK_TTL_MS) {
            return { action: "in_flight", app };
        }

        txn.update(applicationRef, {
            "hrNotificationEmail.status": "sending",
            "hrNotificationEmail.to": HR_NOTIFICATION_EMAIL,
            "hrNotificationEmail.attempts": admin.firestore.FieldValue.increment(1),
            "hrNotificationEmail.lastAttemptAt": admin.firestore.FieldValue.serverTimestamp(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        return { action: "send", app };
    });

    if (claimResult.action === "already_sent") {
        return { hrEmailStatus: "sent", alreadySent: true };
    }
    if (claimResult.action === "in_flight") {
        return { hrEmailStatus: "pending" };
    }

    const { app } = claimResult;
    const { transporter, from, error: configError } = transportResult || createRecruitmentTransporter();

    if (configError || !transporter) {
        console.error("submitPublicApplication HR SMTP config missing.");
        await applicationRef.update({
            "hrNotificationEmail.status": "failed",
            "hrNotificationEmail.lastError": configError || "Recruitment email service is not configured.",
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }).catch(() => {});
        return { hrEmailStatus: "failed" };
    }

    const candidateEmail = String(app.applicantEmail || "")
        .replace(/[\r\n]+/g, "")
        .trim()
        .toLowerCase();

    const rendered = renderHrApplicationNotificationEmail({
        applicationId: applicationId || applicationRef.id,
        jobTitle: app.jobTitle,
        companyName: app.companyName || "Sherize",
        candidateName: app.applicantName,
        candidateEmail,
        candidatePhone: app.applicantPhone,
        hasResume: Boolean(app.resumePath),
    });

    try {
        const info = await transporter.sendMail({
            from,
            to: HR_NOTIFICATION_EMAIL,
            ...(EMAIL_PATTERN.test(candidateEmail) ? { replyTo: candidateEmail } : {}),
            subject: rendered.subject,
            text: rendered.text,
            html: rendered.html,
        });

        await applicationRef.update({
            "hrNotificationEmail.status": "sent",
            "hrNotificationEmail.sentAt": admin.firestore.FieldValue.serverTimestamp(),
            "hrNotificationEmail.lastError": null,
            "hrNotificationEmail.messageId": info?.messageId || null,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }).catch(() => {});

        return { hrEmailStatus: "sent" };
    } catch (err) {
        console.error("submitPublicApplication HR notification email error:", {
            code: err?.code,
            responseCode: err?.responseCode,
            command: err?.command,
        });
        await applicationRef.update({
            "hrNotificationEmail.status": "failed",
            "hrNotificationEmail.lastError": "HR notification email delivery failed.",
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }).catch(() => {});

        return { hrEmailStatus: "failed" };
    }
}

async function handleRetryEmail(data, context, db) {
    const applicationId = data && typeof data.applicationId === "string" ? data.applicationId.trim() : "";
    const retryToken = data && typeof data.retryToken === "string" ? data.retryToken.trim() : "";

    if (!applicationId) {
        throw new functions.https.HttpsError("invalid-argument", "Application ID is required.");
    }

    const applicationRef = db.collection("job_applications").doc(applicationId);
    const snap = await applicationRef.get();
    if (!snap.exists) {
        throw new functions.https.HttpsError("not-found", "Application not found.");
    }

    const app = snap.data() || {};
    const uid = context.auth ? context.auth.uid : null;
    const isOwner = Boolean(uid && app.applicantUid && app.applicantUid === uid);
    const tokenValid = Boolean(
        retryToken &&
        app.emailRetryTokenHash &&
        timingSafeEqualStrings(sha256(retryToken), app.emailRetryTokenHash)
    );

    if (app.confirmationEmail?.status === "sent") {
        if (!isOwner && !tokenValid) {
            throw new functions.https.HttpsError("permission-denied", "Not authorized for this application.");
        }
        return { id: applicationId, success: true, emailStatus: "sent", alreadySent: true };
    }

    if (!isOwner && !tokenValid) {
        throw new functions.https.HttpsError("permission-denied", "Not authorized to retry confirmation email.");
    }

    const result = await deliverConfirmationEmail({ db, applicationRef });
    return {
        id: applicationId,
        success: true,
        emailStatus: result.emailStatus,
        ...(result.emailError ? { emailError: result.emailError } : {}),
        ...(result.emailStatus === "failed" && retryToken ? { retryToken } : {}),
    };
}

async function handleCleanupUpload(data, context, db, bucket) {
    const uid = context.auth ? context.auth.uid : null;
    const jobId = data && typeof data.jobId === "string" ? data.jobId.trim() : "";
    const submissionId = data && typeof data.submissionId === "string" ? data.submissionId.trim() : "";
    const uploadToken = data && typeof data.uploadToken === "string" ? data.uploadToken.trim() : "";
    const resumePath = data && typeof data.resumePath === "string" ? data.resumePath.trim() : "";

    if (!jobId || !SAFE_TOKEN_PATTERN.test(submissionId) || !SAFE_TOKEN_PATTERN.test(uploadToken) || !resumePath) {
        throw new functions.https.HttpsError("invalid-argument", "Invalid cleanup request.");
    }

    const deleted = await safeDeleteOwnedUpload({
        db,
        bucket,
        resumePath,
        uid,
        jobId,
        submissionId,
        uploadToken,
    });
    return { success: true, deleted };
}

exports.submitPublicApplication = functions
    .region(REGION)
    .runWith({
        timeoutSeconds: 30,
        memory: "256MB",
        secrets: RECRUITMENT_SMTP_SECRETS,
    })
    .https.onCall(async (data, context) => {
        const db = admin.firestore();
        const bucket = getStorageBucket();
        const action = data && typeof data.action === "string" ? data.action.trim() : "submit";

        if (action === "retryEmail") {
            return handleRetryEmail(data, context, db);
        }
        if (action === "cleanupUpload") {
            return handleCleanupUpload(data, context, db, bucket);
        }
        if (action !== "submit") {
            throw new functions.https.HttpsError("invalid-argument", "Unsupported action.");
        }

        const uid = context.auth ? context.auth.uid : null;
        const jobId = data && typeof data.jobId === "string" ? data.jobId.trim() : "";
        const jobTitle = data && typeof data.jobTitle === "string" ? data.jobTitle.trim() : "";
        const name = data && typeof data.name === "string" ? data.name.trim() : "";
        const email = data && typeof data.email === "string" ? data.email.trim().toLowerCase() : "";
        const phone = normalizePhone(data && typeof data.phone === "string" ? data.phone : "");
        const submissionId = data && typeof data.submissionId === "string" ? data.submissionId.trim() : "";
        const uploadToken = data && typeof data.uploadToken === "string" ? data.uploadToken.trim() : "";
        const resumePath = data && typeof data.resumePath === "string" ? data.resumePath.trim() : "";
        const resumeFileNameInput = data && typeof data.resumeFileName === "string" ? data.resumeFileName.trim() : "";
        const clientPlatform = data && typeof data.clientPlatform === "string" ? data.clientPlatform.trim() : "";
        const flowVersion = Number(data && data.flowVersion ? data.flowVersion : 1);
        const requireResume = flowVersion >= 2 || Boolean(data && data.requireResume) || Boolean(resumePath);

        const cleanupIfOwned = async () => {
            if (!resumePath || !SAFE_TOKEN_PATTERN.test(submissionId) || !SAFE_TOKEN_PATTERN.test(uploadToken)) {
                return;
            }
            await safeDeleteOwnedUpload({
                db,
                bucket,
                resumePath,
                uid,
                jobId,
                submissionId,
                uploadToken,
            });
        };

        // ── Candidate & Input Validation ─────────────────────────
        if (!jobId || jobId.length > 128) {
            await cleanupIfOwned();
            throw new functions.https.HttpsError("invalid-argument", "Job is required.");
        }
        if (name.length < 2 || name.length > 120) {
            await cleanupIfOwned();
            throw new functions.https.HttpsError("invalid-argument", "Enter your full name.");
        }
        if (!PHONE_PATTERN.test(phone)) {
            await cleanupIfOwned();
            throw new functions.https.HttpsError("invalid-argument", "Enter a valid 10-digit mobile number.");
        }
        if (requireResume && !email) {
            await cleanupIfOwned();
            throw new functions.https.HttpsError("invalid-argument", "Enter your email address.");
        }
        if (email && !EMAIL_PATTERN.test(email)) {
            await cleanupIfOwned();
            throw new functions.https.HttpsError("invalid-argument", "Enter a valid email address.");
        }

        if (requireResume) {
            if (!SAFE_TOKEN_PATTERN.test(submissionId) || !SAFE_TOKEN_PATTERN.test(uploadToken)) {
                throw new functions.https.HttpsError("invalid-argument", "Invalid application upload session.");
            }
            if (!resumePath) {
                throw new functions.https.HttpsError("invalid-argument", "Please upload your resume (PDF, DOC, or DOCX up to 5 MB).");
            }
        }

        // ── Validate Job & Deadline ──────────────────────────────
        const jobRef = db.collection("job_postings").doc(jobId);
        const preflightJobSnap = await jobRef.get();
        if (!preflightJobSnap.exists || preflightJobSnap.data().status !== "open") {
            await cleanupIfOwned();
            throw new functions.https.HttpsError(
                "failed-precondition",
                "This opening is no longer accepting applications."
            );
        }
        const preflightJobData = preflightJobSnap.data() || {};
        if (isDeadlineExpired(preflightJobData)) {
            await cleanupIfOwned();
            throw new functions.https.HttpsError(
                "failed-precondition",
                "The application deadline for this opening has passed."
            );
        }

        // ── Validate Resume Ownership & File Requirements ────────
        let verifiedResume = null;
        if (resumePath) {
            verifiedResume = await verifyOwnedStorageResume({
                bucket,
                resumePath,
                uid,
                jobId,
                submissionId,
                uploadToken,
            });
            if (!verifiedResume.valid) {
                await cleanupIfOwned();
                throw new functions.https.HttpsError("invalid-argument", verifiedResume.reason);
            }
        }

        const resolvedJobTitle = String(preflightJobData.title || jobTitle || "").trim() || "Open Position";
        const companyName = await resolveCompanyName(db, preflightJobData);
        const generatedRetryToken = email ? crypto.randomBytes(24).toString("hex") : "";

        // ── Atomic Save & Safe Retry Deduplication ───────────────
        let txResult;
        try {
            txResult = await db.runTransaction(async (txn) => {
                const jobSnap = await txn.get(jobRef);
                if (!jobSnap.exists || jobSnap.data().status !== "open") {
                    throw new functions.https.HttpsError(
                        "failed-precondition",
                        "This opening is no longer accepting applications."
                    );
                }
                const liveJobData = jobSnap.data() || {};
                if (isDeadlineExpired(liveJobData)) {
                    throw new functions.https.HttpsError(
                        "failed-precondition",
                        "The application deadline for this opening has passed."
                    );
                }

                const appsCollection = db.collection("job_applications");
                const queries = [
                    txn.get(
                        appsCollection
                            .where("jobId", "==", jobId)
                            .where("applicantPhone", "==", phone)
                            .limit(1)
                    ),
                ];
                if (uid) {
                    queries.push(
                        txn.get(
                            appsCollection
                                .where("jobId", "==", jobId)
                                .where("applicantUid", "==", uid)
                                .limit(1)
                        )
                    );
                }
                const submissionRef = SAFE_TOKEN_PATTERN.test(submissionId)
                    ? appsCollection.doc(submissionId)
                    : null;
                if (submissionRef) {
                    queries.push(txn.get(submissionRef));
                }
                if (resumePath) {
                    queries.push(
                        txn.get(
                            appsCollection
                                .where("resumePath", "==", resumePath)
                                .limit(1)
                        )
                    );
                }

                const results = await Promise.all(queries);
                let idx = 0;
                const byPhoneSnap = results[idx++];
                const byUidSnap = uid ? results[idx++] : null;
                const bySubmissionSnap = submissionRef ? results[idx++] : null;
                const byResumeSnap = resumePath ? results[idx] : null;

                const existingDoc =
                    (bySubmissionSnap && bySubmissionSnap.exists ? bySubmissionSnap : null) ||
                    (!byPhoneSnap.empty ? byPhoneSnap.docs[0] : null) ||
                    (byUidSnap && !byUidSnap.empty ? byUidSnap.docs[0] : null);

                if (existingDoc) {
                    const existingData = existingDoc.data() || {};
                    const isIdempotentRetry = Boolean(
                        submissionId &&
                        existingData.submissionId === submissionId &&
                        (!resumePath || existingData.resumePath === resumePath) &&
                        (!uid || existingData.applicantUid === uid)
                    );
                    if (isIdempotentRetry) {
                        return {
                            applicationRef: existingDoc.ref,
                            applicationId: existingDoc.id,
                            deduplicated: true,
                            existingEmailStatus: existingData.confirmationEmail?.status || "skipped",
                            existingHrEmailStatus: existingData.hrNotificationEmail?.status || "pending",
                        };
                    }
                    throw new functions.https.HttpsError(
                        "already-exists",
                        "You've already applied to this opening."
                    );
                }

                if (byResumeSnap && !byResumeSnap.empty) {
                    throw new functions.https.HttpsError(
                        "already-exists",
                        "This resume has already been submitted with another application."
                    );
                }

                const newRef = submissionRef || appsCollection.doc();
                const source = uid ? (clientPlatform || "applicant") : "public";
                const record = {
                    jobId,
                    jobTitle: resolvedJobTitle,
                    companyName,
                    applicantName: name,
                    applicantPhone: phone,
                    applicantEmail: email,
                    applicantUid: uid,
                    source,
                    status: "applied",
                    createdAt: admin.firestore.FieldValue.serverTimestamp(),
                    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
                    ...(submissionId ? { submissionId } : {}),
                    ...(verifiedResume
                        ? {
                              resumePath,
                              resumeFileName: (resumeFileNameInput || verifiedResume.fileName).slice(0, 180),
                              resumeContentType: verifiedResume.contentType,
                              resumeSize: verifiedResume.size,
                              resumeUploadedAt: admin.firestore.FieldValue.serverTimestamp(),
                          }
                        : {}),
                    confirmationEmail: email
                        ? {
                              status: "pending",
                              to: email,
                              attempts: 0,
                              lastAttemptAt: null,
                              sentAt: null,
                              lastError: null,
                              messageId: null,
                          }
                        : {
                              status: "skipped",
                              to: "",
                              attempts: 0,
                          },
                    hrNotificationEmail: {
                        status: "pending",
                        to: HR_NOTIFICATION_EMAIL,
                        attempts: 0,
                        lastAttemptAt: null,
                        sentAt: null,
                        lastError: null,
                        messageId: null,
                    },
                    ...(generatedRetryToken ? { emailRetryTokenHash: sha256(generatedRetryToken) } : {}),
                };

                txn.set(newRef, record);
                return {
                    applicationRef: newRef,
                    applicationId: newRef.id,
                    deduplicated: false,
                    existingEmailStatus: email ? "pending" : "skipped",
                    existingHrEmailStatus: "pending",
                };
            });
        } catch (err) {
            await cleanupIfOwned();
            throw err;
        }

        // ── Recruitment Emails (independent, non-blocking for saved app) ──
        let cachedTransport = null;
        const getTransportResult = () => {
            if (!cachedTransport) {
                cachedTransport = createRecruitmentTransporter();
            }
            return cachedTransport;
        };

        let emailOutcome;
        if (!email) {
            emailOutcome = { emailStatus: "skipped" };
        } else if (txResult.deduplicated && txResult.existingEmailStatus === "sent") {
            emailOutcome = { emailStatus: "sent" };
        } else {
            try {
                emailOutcome = await deliverConfirmationEmail({
                    db,
                    applicationRef: txResult.applicationRef,
                    retryTokenToPersist: txResult.deduplicated ? generatedRetryToken : null,
                    transportResult: getTransportResult(),
                });
            } catch (err) {
                console.error("submitPublicApplication confirmation email dispatch error:", {
                    code: err?.code,
                    message: err?.message,
                });
                emailOutcome = {
                    emailStatus: "failed",
                    emailError: "Your application was received, but we couldn't send the confirmation email yet.",
                };
            }
        }

        let hrEmailOutcome;
        if (txResult.deduplicated && txResult.existingHrEmailStatus === "sent") {
            hrEmailOutcome = { hrEmailStatus: "sent" };
        } else {
            try {
                hrEmailOutcome = await deliverHrNotificationEmail({
                    db,
                    applicationRef: txResult.applicationRef,
                    applicationId: txResult.applicationId,
                    transportResult: getTransportResult(),
                });
            } catch (err) {
                console.error("submitPublicApplication HR notification dispatch error:", {
                    code: err?.code,
                    message: err?.message,
                });
                hrEmailOutcome = { hrEmailStatus: "failed" };
            }
        }

        return {
            id: txResult.applicationId,
            success: true,
            emailStatus: emailOutcome.emailStatus,
            hrEmailStatus: hrEmailOutcome.hrEmailStatus,
            deduplicated: txResult.deduplicated,
            ...(emailOutcome.emailError ? { emailError: emailOutcome.emailError } : {}),
            ...(emailOutcome.emailStatus === "failed" ? { retryToken: generatedRetryToken } : {}),
        };
    });
