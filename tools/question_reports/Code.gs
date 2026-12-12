const REPORT_TO = 'devopsquizs@gmail.com';
const MAX_DAILY = 50;

function doPost(event) {
  const receipt = accepted => ContentService.createTextOutput(JSON.stringify({accepted})).setMimeType(ContentService.MimeType.JSON);
  const raw = event && event.postData && event.postData.contents;
  if (!raw || raw.length > 10000) return receipt(false);
  let data;
  try { data = JSON.parse(raw); } catch (_) { return receipt(false); }
  if (!data || !['inaccurate_answer', 'unclear_question', 'incorrect_options', 'other'].includes(data.reportCategory)) return receipt(false);
  for (const [field, limit] of Object.entries({questionId:200, questionText:3000, category:100, language:16})) {
    if (typeof data[field] !== 'string' || !data[field].trim() || data[field].length > limit) return receipt(false);
  }
  if (!/^[a-z]{2,8}(-[a-z0-9]{2,8})?$/.test(data.language)) return receipt(false);
  const lock = LockService.getScriptLock();
  if (!lock.tryLock(3000)) return receipt(false);
  try {
    const sheet = reportSheet();
    const last = sheet.getLastRow();
    const count = Math.min(last - 1, MAX_DAILY);
    const recent = count ? sheet.getRange(last - count + 1, 1, count, 2).getValues().filter(row => Number(row[0]) > Date.now() - 86400000) : [];
    const key = Utilities.base64EncodeWebSafe(Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, JSON.stringify([data.questionId, data.language, data.reportCategory]), Utilities.Charset.UTF_8));
    if (recent.some(row => row[1] === key)) return receipt(true);
    if (recent.length >= MAX_DAILY) return receipt(false);
    const fields = [data.questionId, data.language, data.reportCategory, data.category, data.questionText];
    sheet.appendRow([new Date(), key, 'Pending', ...fields.map(value => "'" + value)]);
    SpreadsheetApp.flush();
    try {
      if (MailApp.getRemainingDailyQuota() > 0) {
        MailApp.sendEmail(REPORT_TO, 'DevOps Quiz: question report', fields.join('\n'));
        sheet.getRange(last + 1, 3).setValue('Sent');
      }
    } catch (error) { console.warn('Report saved; email not confirmed.'); }
    return receipt(true);
  } finally { lock.releaseLock(); }
}

function reportSheet() {
  const props = PropertiesService.getScriptProperties();
  const id = props.getProperty('reportsSheet');
  if (id) return SpreadsheetApp.openById(id).getSheets()[0];
  const book = SpreadsheetApp.create('DevOps Quiz - private question reports');
  const sheet = book.getSheets()[0];
  sheet.appendRow(['Received', 'Duplicate key', 'Email status', 'Question ID', 'Language', 'Reason', 'Category', 'Question']);
  props.setProperty('reportsSheet', book.getId());
  return sheet;
}