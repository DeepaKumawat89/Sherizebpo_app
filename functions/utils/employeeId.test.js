const { allocateEmployeeId, employeeIdCandidates, idToEmail } = require("./employeeId");

function firestoreWithUsers(users = {}) {
    const documents = new Map(Object.entries(users));
    const writes = [];
    const collection = (name) => ({
        doc: (id) => ({ path: `${name}/${id}` }),
        where: (field, _operator, value) => ({
            collection: name,
            field,
            value,
            limit: () => ({ collection: name, field, value }),
        }),
    });
    const snapshot = (value) => ({
        exists: value !== undefined,
        data: () => value,
    });
    const db = {
        collection: jest.fn(collection),
        runTransaction: jest.fn(async (callback) => callback({
            get: jest.fn(async (reference) => {
                if (reference.collection) {
                    const matches = [...documents.entries()].filter(([path, data]) =>
                        path.startsWith(`${reference.collection}/`) &&
                        data[reference.field] === reference.value
                    );
                    return { empty: matches.length === 0, docs: matches };
                }
                return snapshot(documents.get(reference.path));
            }),
            set: jest.fn((reference, data, options) => {
                const next = options?.merge
                    ? { ...(documents.get(reference.path) || {}), ...data }
                    : data;
                documents.set(reference.path, next);
                writes.push({ path: reference.path, data });
            }),
        })),
    };
    return { db, documents, writes };
}

describe("Employee ID helpers", () => {
    test("accepts four-digit Employee IDs with or without a hyphen", () => {
        expect(employeeIdCandidates("shr-4450")).toEqual(["SHR-4450", "SHR4450"]);
        expect(employeeIdCandidates("SHR4450")).toEqual(["SHR-4450", "SHR4450"]);
    });

    test("keeps older six-digit worker IDs login-compatible", () => {
        expect(employeeIdCandidates("SHR123456")).toEqual(["SHR123456", "SHR-123456"]);
    });

    test("rejects unrelated identifiers", () => {
        expect(employeeIdCandidates("EMP-1024")).toEqual([]);
    });

    test("maps an Employee ID to the internal Firebase login email", () => {
        expect(idToEmail("SHR-4450")).toBe("shr-4450@sherize.app");
    });

    test("atomically retries existing-ID collisions without widening beyond four digits", async () => {
        const { db, writes } = firestoreWithUsers({
            "users/existing": { employeeId: "SHR-1000" },
        });
        jest.spyOn(Math, "random")
            .mockReturnValueOnce(0)
            .mockReturnValueOnce(0.5);

        await expect(allocateEmployeeId(db, "user:new-user")).resolves.toBe("SHR-5500");
        expect(writes).toEqual(expect.arrayContaining([
            expect.objectContaining({ path: "employee_id_reservations/SHR-5500" }),
        ]));
        Math.random.mockRestore();
    });

    test("returns the same reserved ID when registration is retried", async () => {
        const { db } = firestoreWithUsers();
        jest.spyOn(Math, "random")
            .mockReturnValueOnce(0.25)
            .mockReturnValueOnce(0.75);

        const first = await allocateEmployeeId(db, "user:retry-user");
        const retry = await allocateEmployeeId(db, "user:retry-user");

        expect(retry).toBe(first);
        Math.random.mockRestore();
    });

    test("does not give the same reserved ID to a different registration", async () => {
        const { db } = firestoreWithUsers();
        jest.spyOn(Math, "random")
            .mockReturnValueOnce(0.1)
            .mockReturnValueOnce(0.1)
            .mockReturnValueOnce(0.2);

        await expect(allocateEmployeeId(db, "user:first")).resolves.toBe("SHR-1900");
        await expect(allocateEmployeeId(db, "user:second")).resolves.toBe("SHR-2800");
        Math.random.mockRestore();
    });

    test("assigns a new ID with its reservation and preserves an existing ID", async () => {
        const { db, documents } = firestoreWithUsers({
            "users/existing": { employeeId: "SHR123456", workerId: "SHR123456" },
        });
        jest.spyOn(Math, "random").mockReturnValue(0.4);

        await expect(allocateEmployeeId(db, "user:new", {
            userRef: db.collection("users").doc("new"),
        })).resolves.toBe("SHR-4600");
        await expect(allocateEmployeeId(db, "user:existing", {
            userRef: db.collection("users").doc("existing"),
        })).resolves.toBe("SHR123456");

        expect(documents.get("users/new")).toMatchObject({
            employeeId: "SHR-4600",
            workerId: "SHR-4600",
        });
        expect(documents.get("users/existing")).toEqual({
            employeeId: "SHR123456",
            workerId: "SHR123456",
        });
        Math.random.mockRestore();
    });
});
