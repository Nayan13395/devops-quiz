# DevOps Quiz privacy policy (draft for publisher review)

## Using the app

Many quiz and game activities work on your device. The app stores information such as preferences, saved question identifiers, and progress locally. Features such as account sign-in, online rankings, referrals, and submitting question reports use online services.

## Accounts and online features

DevOps Quiz uses Google Firebase Authentication. If you choose Google or GitHub sign-in, the provider and Firebase process your sign-in and associated account information. GitHub sign-in requests access to your profile and email addresses, not to your repositories. The app uses your Firebase user identifier and can remember your display name on your device.

Online leaderboard features process player identifiers, scores, and ranking information using Google Cloud Firestore and Firebase Functions. Leaderboard entries can show a display name and profile image to other signed-in players. Referral features use identifiers, referral codes, claims, and reward records to track valid referrals.

## Question reports

In builds where reporting is configured, choosing a report reason sends the question identifier, question text, category, language, and reason to the publisher's Google Apps Script endpoint. The script records accepted reports in a non-public Google Sheet and attempts to notify the publisher by email. The report payload does not include your email address or account identifier.

## Your choices and contact

You can change your app preferences, remove saved questions, and sign out. Clearing app storage removes local app data; it does not by itself delete online records. For privacy questions or requests concerning your online data, contact devopsquizs@gmail.com. Do not send passwords, tokens, or other credentials.

---

**Publisher review note (remove before publication):** Confirm the responsible publisher and contact, actual production services and audiences, retention periods and deletion process (including backups and any legally required exceptions), and any additional disclosures applicable to your users. Reconcile this text with the shipped versions and the Google Play Data safety declaration before replacing the current public policy. This draft is not the live policy.