const functions = require("firebase-functions/v1");

/**
 * Safely read legacy v1 `functions.config()` without crashing 2nd Gen (Cloud Run)
 * containers where `process.env.K_CONFIGURATION` is set and `functions.config()`
 * throws at module load time.
 */
function safeFunctionsConfig() {
    if (process.env.K_CONFIGURATION) return {};
    try {
        return functions.config() || {};
    } catch {
        return {};
    }
}

module.exports = { safeFunctionsConfig };
