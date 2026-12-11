/**
 * Editable HR notification email template for new job applications.
 *
 * Note: Do not attach or include resume files/links in this email.
 * Resumes remain private and accessible only through the Admin portal.
 */

function sanitizeHeaderText(value, fallback = "") {
    const clean = String(value == null ? "" : value)
        .replace(/[\r\n]+/g, " ")
        .trim();
    return clean || fallback;
}

function escapeHtml(text) {
    return String(text)
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;")
        .replace(/'/g, "&#39;");
}

function renderHrApplicationNotificationEmail({
    applicationId,
    jobTitle,
    companyName,
    candidateName,
    candidateEmail,
    candidatePhone,
    hasResume = false,
}) {
    const safeApplicationId = sanitizeHeaderText(applicationId, "N/A");
    const safeJobTitle = sanitizeHeaderText(jobTitle, "Open Position");
    const safeCompanyName = sanitizeHeaderText(companyName, "Sherize");
    const safeCandidateName = sanitizeHeaderText(candidateName, "Applicant");
    const safeCandidateEmail = sanitizeHeaderText(candidateEmail, "Not provided");
    const safeCandidatePhone = sanitizeHeaderText(candidatePhone, "Not provided");
    const resumeSummary = hasResume
        ? "Uploaded (access via Admin portal -> Jobs & Hiring)"
        : "Not uploaded";

    const subject = `New Job Application – ${safeJobTitle} (${safeCandidateName})`;

    const text = [
        `New Job Application received for ${safeCompanyName}`,
        "",
        `Job Title: ${safeJobTitle}`,
        `Candidate Name: ${safeCandidateName}`,
        `Email: ${safeCandidateEmail}`,
        `Phone: ${safeCandidatePhone}`,
        `Application ID: ${safeApplicationId}`,
        `Resume: ${resumeSummary}`,
        "",
        "Reply to this email to contact the candidate directly, or review the application and download the resume in the Sherize Admin portal.",
    ].join("\n");

    const rows = [
        ["Job Title", safeJobTitle],
        ["Candidate Name", safeCandidateName],
        ["Email", safeCandidateEmail],
        ["Phone", safeCandidatePhone],
        ["Application ID", safeApplicationId],
        ["Resume", resumeSummary],
    ]
        .map(
            ([label, value]) =>
                `<tr>` +
                `<td style="padding: 8px 12px; border: 1px solid #e2e8f0; background: #f8fafc; font-weight: 600; color: #334155; width: 160px;">${escapeHtml(label)}</td>` +
                `<td style="padding: 8px 12px; border: 1px solid #e2e8f0; color: #0f172a;">${escapeHtml(value)}</td>` +
                `</tr>`
        )
        .join("");

    const html = [
        '<div style="font-family: Arial, Helvetica, sans-serif; color: #1e293b; font-size: 14px; max-width: 620px; margin: 0 auto; padding: 24px 16px;">',
        `<h2 style="margin: 0 0 12px; font-size: 18px; color: #0f172a;">New Job Application</h2>`,
        `<p style="margin: 0 0 16px; line-height: 1.5;">A new job application was submitted on ${escapeHtml(safeCompanyName)}.</p>`,
        `<table style="width: 100%; border-collapse: collapse; margin: 0 0 16px; font-size: 14px;">${rows}</table>`,
        '<p style="margin: 0; color: #475569; line-height: 1.5;">Reply directly to this email to contact the candidate, or open the Sherize Admin portal (Jobs &amp; Hiring) to review the application and download the resume.</p>',
        "</div>",
    ].join("");

    return { subject, text, html };
}

module.exports = {
    renderHrApplicationNotificationEmail,
};
