const test = require("node:test");
const assert = require("node:assert/strict");
const {
  REPORT_RECIPIENT,
  validateReportPayload,
  reportRateKey,
  buildEmailPayload,
} = require("./question_report_logic");

test("report payload validation preserves question identity and metadata", () => {
  const report = validateReportPayload({
    questionId: "Docker:3:7",
    questionText: "Which command is used to build an image?",
    category: "Docker",
    language: "HI",
    reportCategory: "incorrect_options",
  });

  assert.deepEqual(report, {
    questionId: "Docker:3:7",
    questionText: "Which command is used to build an image?",
    category: "Docker",
    language: "hi",
    reportCategory: "incorrect_options",
  });
});

test("report payload validation rejects missing and unsafe fields", () => {
  for (const payload of [
    null,
    {},
    {questionId: "x", questionText: "text", category: "Linux",
      language: "xx", reportCategory: "unknown"},
  ]) {
    assert.throws(() => validateReportPayload(payload));
  }
});

test("rate keys use uid or a hashed network address", () => {
  assert.equal(reportRateKey("user-123", {}), "uid:user-123");
  assert.notEqual(
      reportRateKey(null, {ip: "192.0.2.1"}),
      reportRateKey(null, {ip: "192.0.2.2"}),
  );
});

test("email queue payload is addressed server-side", () => {
  const mail = buildEmailPayload({
    questionId: "AWS:1:2",
    questionText: "Question text",
    category: "AWS",
    language: "en",
    reportCategory: "inaccurate_answer",
  });

  assert.deepEqual(mail.to, [REPORT_RECIPIENT]);
  assert.match(mail.message.text, /AWS/);
  assert.match(mail.message.text, /en/);
});
