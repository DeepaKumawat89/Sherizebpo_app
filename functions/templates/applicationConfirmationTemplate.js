/**
 * Editable confirmation email template for job applications.
 *
 * Supported placeholders in SUBJECT_TEMPLATE and BODY_TEMPLATE:
 *   {{candidateName}}
 *   {{jobTitle}}
 *   {{companyName}}
 *
 * Note: Do not attach or link the applicant's resume in this email.
 */

const SUBJECT_TEMPLATE = "Application received – {{jobTitle}} | {{companyName}}";

const BODY_TEMPLATE = [
    "Hi {{candidateName}},",
    "",
    "Thank you for applying for the {{jobTitle}} position at {{companyName}}. We’ve received your application and resume. Our recruitment team will contact you if you’re shortlisted.",
    "",
    "Regards,",
    "Recruitment Team",
    "{{companyName}}",
].join("\n");

function replacePlaceholders(template, variables) {
    return String(template).replace(/\{\{\s*(candidateName|jobTitle|companyName)\s*\}\}/g, (_, key) => {
        const value = variables[key];
        return value == null ? "" : String(value).trim();
    });
}

function escapeHtml(text) {
    return String(text)
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;")
        .replace(/'/g, "&#39;");
}

function renderHtmlFromText(text) {
    const paragraphs = String(text)
        .split(/\r?\n\r?\n+/)
        .map((block) => block.trim())
        .filter(Boolean)
        .map((block) => {
            const lines = block.split(/\r?\n/).map(escapeHtml).join("<br>");
            return `<p style="margin: 0 0 16px; line-height: 1.6;">${lines}</p>`;
        })
        .join("");

    return [
        '<div style="font-family: Arial, Helvetica, sans-serif; color: #1e293b; font-size: 15px; max-width: 600px; margin: 0 auto; padding: 24px 16px;">',
        paragraphs,
        "</div>",
    ].join("");
}

function renderApplicationConfirmationEmail({ candidateName, jobTitle, companyName }) {
    const variables = {
        candidateName: String(candidateName || "Applicant").trim() || "Applicant",
        jobTitle: String(jobTitle || "Open Position").trim() || "Open Position",
        companyName: String(companyName || "Sherize").trim() || "Sherize",
    };

    const subject = replacePlaceholders(SUBJECT_TEMPLATE, variables).replace(/[\r\n]+/g, " ").trim();
    const text = replacePlaceholders(BODY_TEMPLATE, variables).trim();
    const html = renderHtmlFromText(text);

    return { subject, text, html };
}

module.exports = {
    SUBJECT_TEMPLATE,
    BODY_TEMPLATE,
    renderApplicationConfirmationEmail,
};
