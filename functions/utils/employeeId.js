const crypto = require("crypto");

const EMPLOYEE_LOGIN_DOMAIN = "sherize.app";
const MAX_ALLOCATION_ATTEMPTS = 100;

function employeeIdCandidates(value) {
    const compact = String(value || "").trim().toUpperCase().replace(/[^A-Z0-9]/g, "");
    const match = compact.match(/^SHR(\d{4}|\d{6})$/);
    if (!match) return [];

    const digits = match[1];
    return digits.length === 4
        ? [`SHR-${digits}`, `SHR${digits}`]
        : [`SHR${digits}`, `SHR-${digits}`];
}

function idToEmail(employeeId) {
    const local = String(employeeId).trim().toLowerCase().replace(/[^a-z0-9._-]/g, "");
    return `${local}@${EMPLOYEE_LOGIN_DOMAIN}`;
}

function existingEmployeeId(data = {}) {
    for (const value of [data.employeeId, data.workerId]) {
        const employeeId = String(value || "").trim();
        if (employeeIdCandidates(employeeId).length > 0) return employeeId;
    }
    return "";
}

function allocationDocumentId(ownerKey) {
    return crypto.createHash("sha256").update(ownerKey).digest("hex");
}

function reservationDocumentId(employeeId) {
    return employeeIdCandidates(employeeId)[0];
}

/**
 * Atomically reserves a globally unique Employee ID for one registration.
 *
 * `ownerKey` must be stable across retries (normally the Firebase Auth uid).
 * When `userRef` is supplied, a newly allocated ID is assigned to that profile
 * in the same transaction. Existing profile IDs are returned unchanged.
 * `validateUser` and `userUpdate` let a trusted caller validate and update the
 * same profile atomically with the reservation (used by KYC approval).
 */
async function allocateEmployeeId(
    db,
    ownerKey,
    { userRef = null, validateUser = null, userUpdate = null } = {}
) {
    const normalizedOwnerKey = String(ownerKey || "").trim();
    if (!normalizedOwnerKey) throw new Error("An Employee ID allocation owner is required.");

    const ownerId = allocationDocumentId(normalizedOwnerKey);
    const allocationRef = db.collection("employee_id_allocations").doc(ownerId);

    for (let attempt = 0; attempt < MAX_ALLOCATION_ATTEMPTS; attempt++) {
        const candidate = `SHR-${1000 + Math.floor(Math.random() * 9000)}`;
        const result = await db.runTransaction(async (transaction) => {
            const allocationSnap = await transaction.get(allocationRef);
            const allocatedId = allocationSnap.exists
                ? existingEmployeeId({ employeeId: allocationSnap.data()?.employeeId })
                : "";

            const userSnap = userRef ? await transaction.get(userRef) : null;
            if (validateUser) validateUser(userSnap);
            const profileId = userSnap?.exists ? existingEmployeeId(userSnap.data()) : "";
            // A profile ID always wins over an allocation document so a legacy
            // or manually restored ID is never replaced during a retry.
            const employeeId = profileId || allocatedId || candidate;
            const reservationRef = db.collection("employee_id_reservations")
                .doc(reservationDocumentId(employeeId));
            const reservationSnap = await transaction.get(reservationRef);

            // Existing IDs are preserved while reservations are introduced
            // alongside legacy profiles. New IDs require an unclaimed document.
            if (!allocatedId && !profileId && reservationSnap.exists) return null;

            if (!allocatedId && !profileId) {
                const candidates = employeeIdCandidates(employeeId);
                for (const field of ["employeeId", "workerId"]) {
                    for (const value of candidates) {
                        const duplicate = await transaction.get(
                            db.collection("users").where(field, "==", value).limit(1)
                        );
                        if (!duplicate.empty) return null;
                    }
                }
            }

            const reservationOwner = reservationSnap.exists
                ? String(reservationSnap.data()?.ownerId || "")
                : "";
            if (!reservationSnap.exists || reservationOwner === ownerId) {
                transaction.set(reservationRef, { employeeId, ownerId }, { merge: true });
            }
            transaction.set(allocationRef, { employeeId, ownerId }, { merge: true });

            if (userRef) {
                const additionalUpdate = typeof userUpdate === "function"
                    ? userUpdate(userSnap, employeeId)
                    : userUpdate;
                const profileUpdate = {
                    ...(!profileId ? { employeeId, workerId: employeeId } : {}),
                    ...(additionalUpdate || {}),
                };
                if (Object.keys(profileUpdate).length > 0) {
                    transaction.set(userRef, profileUpdate, { merge: true });
                }
            }
            return employeeId;
        });

        if (result) return result;
    }
    return null;
}

module.exports = {
    EMPLOYEE_LOGIN_DOMAIN,
    allocateEmployeeId,
    employeeIdCandidates,
    idToEmail,
};
