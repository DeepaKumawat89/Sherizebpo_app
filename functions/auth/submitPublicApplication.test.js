const { Buffer } = require("buffer");
const mockMailSend = jest.fn();
const mockCreateTransport = jest.fn(() => ({ sendMail: mockMailSend }));

jest.mock("nodemailer", () => ({
    createTransport: mockCreateTransport,
}));

const mockFiles = new Map();
const mockDocs = new Map();

function makeDocSnapshot(path, data) {
    const id = path.split("/").pop();
    return {
        id,
        exists: data !== undefined,
        data: () => (data ? JSON.parse(JSON.stringify(data)) : undefined),
        ref: makeDocRef(path),
    };
}

function makeDocRef(path) {
    return {
        id: path.split("/").pop(),
        path,
        get: jest.fn(async () => makeDocSnapshot(path, mockDocs.get(path))),
        set: jest.fn(async (data) => {
            mockDocs.set(path, JSON.parse(JSON.stringify(data)));
        }),
        update: jest.fn(async (patch) => {
            const current = mockDocs.get(path);
            if (!current) throw new Error(`Missing doc: ${path}`);
            const next = { ...current };
            for (const [key, val] of Object.entries(patch)) {
                if (val && val.__op === "delete") {
                    if (key.includes(".")) {
                        const [root, child] = key.split(".");
                        if (next[root]) delete next[root][child];
                    } else {
                        delete next[key];
                    }
                    continue;
                }
                const resolvedVal = val && val.__op === "inc"
                    ? (Number(getNested(next, key) || 0) + val.by)
                    : val;
                if (key.includes(".")) {
                    const [root, child] = key.split(".");
                    next[root] = { ...(next[root] || {}), [child]: resolvedVal };
                } else {
                    next[key] = resolvedVal;
                }
            }
            mockDocs.set(path, next);
        }),
    };
}

function getNested(obj, dotted) {
    return dotted.split(".").reduce((acc, part) => (acc ? acc[part] : undefined), obj);
}

function makeQuery(collectionName, filters = [], limitCount = null) {
    return {
        where: (field, op, value) => makeQuery(collectionName, [...filters, { field, op, value }], limitCount),
        limit: (n) => makeQuery(collectionName, filters, n),
        get: jest.fn(async () => {
            const prefix = `${collectionName}/`;
            let matches = [];
            for (const [path, data] of mockDocs.entries()) {
                if (!path.startsWith(prefix)) continue;
                const ok = filters.every((f) => f.op === "==" && data[f.field] === f.value);
                if (ok) {
                    matches.push(makeDocSnapshot(path, data));
                }
            }
            if (typeof limitCount === "number") {
                matches = matches.slice(0, limitCount);
            }
            return {
                empty: matches.length === 0,
                docs: matches,
            };
        }),
    };
}

let autoIdCounter = 0;

const mockDb = {
    collection: jest.fn((collectionName) => ({
        doc: jest.fn((id) => {
            const docId = id || `auto-${++autoIdCounter}`;
            return makeDocRef(`${collectionName}/${docId}`);
        }),
        where: (field, op, value) => makeQuery(collectionName, [{ field, op, value }]),
    })),
    runTransaction: jest.fn(async (callback) => {
        const txn = {
            get: async (target) => target.get(),
            set: (ref, data) => {
                mockDocs.set(ref.path, JSON.parse(JSON.stringify(data)));
            },
            update: (ref, patch) => ref.update(patch),
        };
        return callback(txn);
    }),
};

const mockBucket = {
    file: jest.fn((path) => ({
        getMetadata: jest.fn(async () => {
            const entry = mockFiles.get(path);
            if (!entry) {
                const err = new Error("Not found");
                err.code = 404;
                throw err;
            }
            return [entry.metadata];
        }),
        download: jest.fn(async ({ start = 0, end = 15 } = {}) => {
            const entry = mockFiles.get(path);
            if (!entry) {
                const err = new Error("Not found");
                err.code = 404;
                throw err;
            }
            return [entry.buffer.subarray(start, end + 1)];
        }),
        delete: jest.fn(async () => {
            mockFiles.delete(path);
        }),
    })),
};

jest.mock("firebase-admin", () => {
    const firestoreFn = jest.fn(() => mockDb);
    firestoreFn.FieldValue = {
        serverTimestamp: jest.fn(() => ({ toMillis: () => Date.now() })),
        increment: jest.fn((by) => ({ __op: "inc", by })),
        delete: jest.fn(() => ({ __op: "delete" })),
    };
    return {
        initializeApp: jest.fn(),
        firestore: firestoreFn,
        storage: jest.fn(() => ({ bucket: jest.fn(() => mockBucket) })),
    };
});

jest.mock("firebase-functions/v1", () => {
    const builder = {
        region: jest.fn(() => builder),
        runWith: jest.fn(() => builder),
        https: {
            onCall: jest.fn((handler) => handler),
            HttpsError: class HttpsError extends Error {
                constructor(code, message) {
                    super(message);
                    this.code = code;
                }
            },
        },
    };
    return builder;
});

const { submitPublicApplication } = require("./submitPublicApplication");
const { renderApplicationConfirmationEmail } = require("../templates/applicationConfirmationTemplate");

describe("applicationConfirmationTemplate", () => {
    test("renders default subject and body with all placeholders and no resume links", () => {
        const rendered = renderApplicationConfirmationEmail({
            candidateName: "Asha Rao",
            jobTitle: "Customer Care Executive",
            companyName: "Sherize",
        });

        expect(rendered.subject).toBe("Application received – Customer Care Executive | Sherize");
        expect(rendered.text).toContain("Hi Asha Rao,");
        expect(rendered.text).toContain("Customer Care Executive position at Sherize");
        expect(rendered.text).toContain("Regards,\nRecruitment Team\nSherize");
        expect(rendered.html).toContain("Hi Asha Rao,");
        expect(rendered.html).not.toContain("job_resumes");
    });
});

describe("submitPublicApplication", () => {
    const validSubmissionId = "sub_1234567890abcdef";
    const validUploadToken = "tok_1234567890abcdef1234";
    const publicResumePath = `job_resumes/public/job-1/${validSubmissionId}/resume.pdf`;

    beforeEach(() => {
        jest.clearAllMocks();
        mockDocs.clear();
        mockFiles.clear();
        autoIdCounter = 0;

        process.env.APPLICATION_SMTP_HOST = "smtp.example.com";
        process.env.APPLICATION_SMTP_PORT = "587";
        process.env.APPLICATION_SMTP_USER = "jobs@sherize.in";
        process.env.APPLICATION_SMTP_PASSWORD = "secret-password";
        process.env.APPLICATION_SMTP_FROM = "Sherize Recruitment <jobs@sherize.in>";

        mockDocs.set("job_postings/job-1", {
            title: "Telecaller Associate",
            status: "open",
            lastDate: "2099-12-31",
            companyName: "Sherize",
        });

        mockFiles.set(publicResumePath, {
            buffer: Buffer.from("%PDF-1.7\nMock PDF content"),
            metadata: {
                size: 1024,
                contentType: "application/pdf",
                metadata: {
                    jobId: "job-1",
                    submissionId: validSubmissionId,
                    uploadToken: validUploadToken,
                },
            },
        });

        mockMailSend.mockResolvedValue({ messageId: "<msg-1@sherize.in>" });
    });

    test("submits application with resume, saves path, sends confirmation email, and supports safe retry", async () => {
        const payload = {
            flowVersion: 2,
            clientPlatform: "employee_portal",
            jobId: "job-1",
            jobTitle: "Telecaller Associate",
            name: "Asha Rao",
            phone: "9876543210",
            email: "asha@example.com",
            submissionId: validSubmissionId,
            uploadToken: validUploadToken,
            resumePath: publicResumePath,
            resumeFileName: "Asha_Resume.pdf",
        };

        const first = await submitPublicApplication(payload, { auth: null });
        expect(first).toMatchObject({
            id: validSubmissionId,
            success: true,
            emailStatus: "sent",
            hrEmailStatus: "sent",
            deduplicated: false,
        });
        expect(mockMailSend).toHaveBeenCalledTimes(2);
        expect(mockMailSend.mock.calls[0][0]).toMatchObject({
            from: "hr@sherize.in",
            to: "asha@example.com",
            replyTo: "hr@sherize.in",
            subject: "Application received – Telecaller Associate | Sherize",
        });
        expect(mockMailSend.mock.calls[0][0].attachments).toBeUndefined();

        expect(mockMailSend.mock.calls[1][0]).toMatchObject({
            from: "hr@sherize.in",
            to: "hr@sherize.in",
            replyTo: "asha@example.com",
            subject: "New Job Application – Telecaller Associate (Asha Rao)",
        });
        expect(mockMailSend.mock.calls[1][0].text).toContain("Telecaller Associate");
        expect(mockMailSend.mock.calls[1][0].text).toContain("Asha Rao");
        expect(mockMailSend.mock.calls[1][0].text).toContain("asha@example.com");
        expect(mockMailSend.mock.calls[1][0].text).toContain("9876543210");
        expect(mockMailSend.mock.calls[1][0].text).toContain(validSubmissionId);
        expect(mockMailSend.mock.calls[1][0].text).not.toContain("job_resumes");
        expect(mockMailSend.mock.calls[1][0].html).not.toContain("job_resumes");
        expect(mockMailSend.mock.calls[1][0].attachments).toBeUndefined();

        const saved = mockDocs.get(`job_applications/${validSubmissionId}`);
        expect(saved.resumePath).toBe(publicResumePath);
        expect(saved.confirmationEmail.status).toBe("sent");
        expect(saved.hrNotificationEmail.status).toBe("sent");

        // Safe retry with the same submissionId does not duplicate doc or either email
        const retry = await submitPublicApplication(payload, { auth: null });
        expect(retry).toMatchObject({
            id: validSubmissionId,
            success: true,
            emailStatus: "sent",
            hrEmailStatus: "sent",
            deduplicated: true,
        });
        expect(mockMailSend).toHaveBeenCalledTimes(2);
    });

    test("rejects expired application deadline and cleans up uploaded resume", async () => {
        mockDocs.set("job_postings/job-1", {
            title: "Expired Role",
            status: "open",
            lastDate: "2020-01-01",
        });

        await expect(
            submitPublicApplication(
                {
                    flowVersion: 2,
                    jobId: "job-1",
                    name: "Asha Rao",
                    phone: "9876543210",
                    email: "asha@example.com",
                    submissionId: validSubmissionId,
                    uploadToken: validUploadToken,
                    resumePath: publicResumePath,
                },
                { auth: null }
            )
        ).rejects.toMatchObject({ code: "failed-precondition" });

        expect(mockFiles.has(publicResumePath)).toBe(false);
    });

    test("rejects mismatched resume ownership without deleting another user's file", async () => {
        await expect(
            submitPublicApplication(
                {
                    flowVersion: 2,
                    jobId: "job-1",
                    name: "Asha Rao",
                    phone: "9876543210",
                    email: "asha@example.com",
                    submissionId: validSubmissionId,
                    uploadToken: "wrong_token_1234567890",
                    resumePath: publicResumePath,
                },
                { auth: null }
            )
        ).rejects.toMatchObject({ code: "permission-denied" });

        expect(mockFiles.has(publicResumePath)).toBe(true);
    });

    test("keeps saved application when email delivery fails and allows email-only retry", async () => {
        mockMailSend.mockRejectedValueOnce(new Error("SMTP timeout"));

        const res = await submitPublicApplication(
            {
                flowVersion: 2,
                jobId: "job-1",
                name: "Asha Rao",
                phone: "9876543210",
                email: "asha@example.com",
                submissionId: validSubmissionId,
                uploadToken: validUploadToken,
                resumePath: publicResumePath,
            },
            { auth: null }
        );

        expect(res.success).toBe(true);
        expect(res.emailStatus).toBe("failed");
        expect(res.hrEmailStatus).toBe("sent");
        expect(typeof res.retryToken).toBe("string");
        const savedAfterFirstAttempt = mockDocs.get(`job_applications/${validSubmissionId}`);
        expect(savedAfterFirstAttempt.confirmationEmail.status).toBe("failed");
        expect(savedAfterFirstAttempt.hrNotificationEmail.status).toBe("sent");

        mockMailSend.mockResolvedValueOnce({ messageId: "<msg-retry@sherize.in>" });
        const retryRes = await submitPublicApplication(
            {
                action: "retryEmail",
                applicationId: res.id,
                retryToken: res.retryToken,
            },
            { auth: null }
        );

        expect(retryRes).toMatchObject({
            id: res.id,
            success: true,
            emailStatus: "sent",
        });
        expect(mockMailSend).toHaveBeenCalledTimes(3);
    });

    test("keeps saved application when HR notification fails and retries only HR on submission retry", async () => {
        mockMailSend
            .mockResolvedValueOnce({ messageId: "<msg-candidate@sherize.in>" })
            .mockRejectedValueOnce(new Error("HR mailbox temporary failure"));

        const payload = {
            flowVersion: 2,
            jobId: "job-1",
            name: "Asha Rao",
            phone: "9876543210",
            email: "asha@example.com",
            submissionId: validSubmissionId,
            uploadToken: validUploadToken,
            resumePath: publicResumePath,
        };

        const first = await submitPublicApplication(payload, { auth: null });
        expect(first).toMatchObject({
            id: validSubmissionId,
            success: true,
            emailStatus: "sent",
            hrEmailStatus: "failed",
            deduplicated: false,
        });

        const saved = mockDocs.get(`job_applications/${validSubmissionId}`);
        expect(saved.confirmationEmail.status).toBe("sent");
        expect(saved.hrNotificationEmail.status).toBe("failed");

        mockMailSend.mockResolvedValueOnce({ messageId: "<msg-hr-retry@sherize.in>" });
        const retry = await submitPublicApplication(payload, { auth: null });
        expect(retry).toMatchObject({
            id: validSubmissionId,
            success: true,
            emailStatus: "sent",
            hrEmailStatus: "sent",
            deduplicated: true,
        });
        expect(mockMailSend).toHaveBeenCalledTimes(3);
        expect(mockMailSend.mock.calls[2][0].to).toBe("hr@sherize.in");
    });

    test("preserves legacy app version submissions without resume", async () => {
        const res = await submitPublicApplication(
            {
                jobId: "job-1",
                jobTitle: "Telecaller Associate",
                name: "Legacy User",
                phone: "9876543211",
                email: "",
            },
            { auth: null }
        );

        expect(res).toMatchObject({
            success: true,
            emailStatus: "skipped",
            hrEmailStatus: "sent",
        });
        expect(mockMailSend).toHaveBeenCalledTimes(1);
        expect(mockMailSend.mock.calls[0][0]).toMatchObject({
            from: "hr@sherize.in",
            to: "hr@sherize.in",
            subject: "New Job Application – Telecaller Associate (Legacy User)",
        });
        expect(mockMailSend.mock.calls[0][0].replyTo).toBeUndefined();
    });

    test("validates authenticated applicant ownership and cleans up invalid file signatures", async () => {
        const authPath = `job_resumes/users/user-42/job-1/${validSubmissionId}/bad.pdf`;
        mockFiles.set(authPath, {
            buffer: Buffer.from("NOT_A_REAL_PDF_FILE"),
            metadata: {
                size: 512,
                contentType: "application/pdf",
                metadata: {
                    ownerUid: "user-42",
                    jobId: "job-1",
                    submissionId: validSubmissionId,
                    uploadToken: validUploadToken,
                },
            },
        });

        await expect(
            submitPublicApplication(
                {
                    flowVersion: 2,
                    jobId: "job-1",
                    name: "Signed Applicant",
                    phone: "9876543212",
                    email: "signed@example.com",
                    submissionId: validSubmissionId,
                    uploadToken: validUploadToken,
                    resumePath: authPath,
                },
                { auth: { uid: "user-42" } }
            )
        ).rejects.toMatchObject({ code: "invalid-argument" });

        expect(mockFiles.has(authPath)).toBe(false);
    });

    test("cleanupUpload deletes an unlinked upload for the owning session", async () => {
        const res = await submitPublicApplication(
            {
                action: "cleanupUpload",
                jobId: "job-1",
                submissionId: validSubmissionId,
                uploadToken: validUploadToken,
                resumePath: publicResumePath,
            },
            { auth: null }
        );

        expect(res).toEqual({ success: true, deleted: true });
        expect(mockFiles.has(publicResumePath)).toBe(false);
    });
});
