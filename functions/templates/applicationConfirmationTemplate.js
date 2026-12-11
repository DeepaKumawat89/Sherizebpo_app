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

const HR_CONTACT_EMAIL = "hr@sherize.in";

const SUBJECT_TEMPLATE = "Application received for {{jobTitle}} | {{companyName}}";

const BODY_TEMPLATE = [
    "Application received",
    "",
    "Hi {{candidateName}},",
    "",
    "Thank you for applying for {{jobTitle}} at {{companyName}}. We’ve received your application.",
    "",
    "What happens next",
    "Our recruitment team will review your application. If you’re shortlisted, we’ll email you about the next steps.",
    "",
    `If you have any questions, reply to this email or contact ${HR_CONTACT_EMAIL}.`,
    "",
    "Best regards,",
    "{{companyName}} Recruitment Team",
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

function renderInlineHtmlLine(line, variables) {
    const tokenPattern = /(\{\{\s*(?:candidateName|jobTitle|companyName)\s*\}\}|hr@sherize\.in)/g;
    let html = "";
    let lastIndex = 0;
    let match;

    while ((match = tokenPattern.exec(line)) !== null) {
        if (match.index > lastIndex) {
            html += escapeHtml(line.slice(lastIndex, match.index));
        }
        const token = match[0];
        if (token === HR_CONTACT_EMAIL) {
            html += `<a href="mailto:${HR_CONTACT_EMAIL}" style="color: #f26a21; font-weight: 600; text-decoration: underline;">${HR_CONTACT_EMAIL}</a>`;
        } else {
            const key = token.replace(/^\{\{\s*|\s*\}\}$/g, "");
            const escapedValue = escapeHtml(variables[key] == null ? "" : String(variables[key]).trim());
            if (key === "jobTitle") {
                html += `<span style="background-color: #fff0e8; color: #17243a; font-weight: 600; padding: 2px 6px; border-radius: 4px;">${escapedValue}</span>`;
            } else {
                html += escapedValue;
            }
        }
        lastIndex = tokenPattern.lastIndex;
    }

    if (lastIndex < line.length) {
        html += escapeHtml(line.slice(lastIndex));
    }
    return html;
}

function renderHtmlFromTemplate(template, variables) {
    const blocks = String(template)
        .split(/\r?\n\r?\n+/)
        .map((block) => block.trim())
        .filter(Boolean);

    const contentHtml = blocks
        .map((block, blockIndex) => {
            const isLastBlock = blockIndex === blocks.length - 1;
            const rawLines = block.split(/\r?\n/).map((line) => line.trim()).filter(Boolean);

            if (blockIndex === 0 && rawLines.length === 1 && rawLines[0] === "Application received") {
                return `<h1 style="margin: 0 0 18px; font-family: Arial, Helvetica, sans-serif; font-size: 20px; line-height: 1.3; font-weight: 700; color: #17243a;">${renderInlineHtmlLine(rawLines[0], variables)}</h1>`;
            }

            if (rawLines.length > 1 && rawLines[0] === "What happens next") {
                const heading = `<h2 style="margin: 0 0 6px; font-family: Arial, Helvetica, sans-serif; font-size: 15px; line-height: 1.4; font-weight: 700; color: #17243a;">${renderInlineHtmlLine(rawLines[0], variables)}</h2>`;
                const body = rawLines
                    .slice(1)
                    .map((line) => renderInlineHtmlLine(line, variables))
                    .join("<br>");
                const marginBottom = isLastBlock ? "0" : "16px";
                return `${heading}<p style="margin: 0 0 ${marginBottom}; font-family: Arial, Helvetica, sans-serif; font-size: 15px; line-height: 1.6; color: #17243a;">${body}</p>`;
            }

            const marginBottom = isLastBlock ? "0" : "16px";
            const joined = rawLines.map((line) => renderInlineHtmlLine(line, variables)).join("<br>");
            return `<p style="margin: 0 0 ${marginBottom}; font-family: Arial, Helvetica, sans-serif; font-size: 15px; line-height: 1.6; color: #17243a;">${joined}</p>`;
        })
        .join("");

    return [
        '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="width: 100%; background-color: #faf7f4; margin: 0; padding: 0;">',
        "<tr>",
        '<td align="center" style="padding: 28px 16px;">',
        '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="width: 100%; max-width: 560px; background-color: #ffffff; border: 1px solid #ece5de; border-top: 4px solid #f26a21; border-radius: 10px;">',
        "<tr>",
        `<td style="padding: 28px 24px; font-family: Arial, Helvetica, sans-serif; font-size: 15px; line-height: 1.6; color: #17243a;">${contentHtml}</td>`,
        "</tr>",
        "</table>",
        "</td>",
        "</tr>",
        "</table>",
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
    const html = renderHtmlFromTemplate(BODY_TEMPLATE, variables);

    return { subject, text, html };
}

module.exports = {
    SUBJECT_TEMPLATE,
    BODY_TEMPLATE,
    renderApplicationConfirmationEmail,
};
