const crypto = require("node:crypto");

const REPORT_RECIPIENT = "devopsquizs@gmail.com";
const REPORT_CATEGORIES = new Set([
  "inaccurate_answer",
  "unclear_question",
  "incorrect_options",
  "other",
]);

function validateReportPayload(payload) {
  if (!payload || typeof payload !== "object" || Array.isArray(payload)) {
    throw new Error("invalid-payload");
  }

  const questionId = typeof payload.questionId === "string"
    ? payload.questionId.trim()
    : "";
  const questionText = typeof payload.questionText === "string"
    ? payload.questionText.trim()
    : "";
  const category = typeof payload.category === "string"
    ? payload.category.trim()
    : "";
  const language = typeof payload.language === "string"
    ? payload.language.trim().toLowerCase()
    : "";
  const reportCategory = typeof payload.reportCategory === "string"
    ? payload.reportCategory.trim()
    : "";

  if (questionId.length < 1 || questionId.length > 200) {
    throw new Error("invalid-question-id");
  }
  if (questionText.length < 1 || questionText.length > 3000) {
    throw new Error("invalid-question-text");
  }
  if (category.length < 1 || category.length > 100) {
    throw new Error("invalid-category");
  }
  if (!/^([a-z]{2,8})(-[a-z0-9]{2,8})?$/.test(language)) {
    throw new Error("invalid-language");
  }
  if (!REPORT_CATEGORIES.has(reportCategory)) {
    throw new Error("invalid-report-category");
  }

  return {
    questionId,
    questionText,
    category,
    language,
    reportCategory,
  };
}

function reportRateKey(uid, rawRequest) {
  if (typeof uid === "string" && uid.length > 0) {
    return `uid:${uid}`;
  }
  const address = typeof rawRequest?.ip === "string"
    ? rawRequest.ip
    : "unknown";
  return `ip:${crypto.createHash("sha256").update(address).digest("hex")}`;
}

function buildEmailPayload(report) {
  return {
    to: [REPORT_RECIPIENT],
    message: {
      subject: `DevOps Quiz question report: ${report.category}`,
      text: [
        "A question was reported in the DevOps Quiz app.",
        "",
        `Question ID: ${report.questionId}`,
        `Question category: ${report.category}`,
        `Report category: ${report.reportCategory}`,
        `Current language: ${report.language}`,
        "",
        "Question text:",
        report.questionText,
      ].join("\n"),
    },
  };
}

module.exports = {
  REPORT_RECIPIENT,
  REPORT_CATEGORIES,
  validateReportPayload,
  reportRateKey,
  buildEmailPayload,
};
