# LUMA final production Android QA

**Test window:** 28-30 November 2026  
**Device:** Samsung SM-E225F, Android 13, physical device over ADB  
**Backend:** `https://lumaword.app`  
**Account:** designated signed-in production test account; credentials omitted  
**Mobile commit:** `3971ed8eda9b598081343e6f5da9e875f7e66b03`

## Release recommendation

**FAIL — do not release Sermon Companion as complete.** The Samsung accepted the short photo and audio uploads, but neither produced extracted notes or a transcript. A written-note recap stayed at `Generating Recap`, and both five-day and seven-day plans stayed `Queued` overnight and after app restart. Memory cards and their practice flow could not be exercised. The production worker state was not directly available for inspection, so the cause of the pending jobs remains unconfirmed. The separate sermon-to-devotional request returned `Too Many Attempts.`. Existing Bible Study generation and Ask LUMA did work on the same production account.

`PASS` below means observed on the physical Samsung against production. Flutter widget tests are listed separately and are **not** evidence of live AI processing.

## Feature results

| Feature | Result | Physical-device observation |
| --- | --- | --- |
| Install, launch, production connection | PASS | ARM64 APK versionCode 2004 installed and launched; production-backed content loaded. |
| Premium designs: Welcome, Today, New Study, Sermon Study, Scripture, Reflect, Plans | PASS | Seven supplied design areas inspected for layout, typography, color, navigation, and scrolling. Qualitative visual review; no pixel-perfect comparison. |
| Registration | NOT TESTED | No second production account created under the designated-account constraint. |
| Login, logout, session persistence | PASS | Signed out, signed back into the designated account, and retained the session across app restart. |
| Profile edit | PASS | Saved a temporary QA name change and restored the original. |
| Password reset request | PASS | Production UI accepted the request and displayed the generic reset-link confirmation. Email delivery and token completion were not verified. |
| Written sermon notes | PASS | Created a short James 1:22 note with title, speaker and reference; reopened and edited the saved study. Key-takeaways input is present in the final editor, but a saved takeaway value was not separately rechecked. |
| Camera capture | PASS | Captured a short non-sensitive physical note using the Samsung camera and attached it to a Companion. |
| Multiple gallery images, upload, original attachments | PASS | Selected two short test images together; camera image plus both gallery originals appeared on the saved Companion. |
| Actual OpenAI image extraction | FAIL | Accepted attachments stayed `Queued` / `Extracting Notes` through the overnight observation; no extracted text was returned. |
| Review/correct extracted notes | BLOCKED | No extraction result existed to review or correct. |
| Microphone permission, record, pause, resume, stop | PASS | Recorded short user-spoken sample; controls and state transitions were exercised on Samsung. |
| Recorded audio upload | PASS | WAV upload was accepted by production. |
| Existing audio-file selection/upload | PASS | Selected a short WAV in Android Files and uploaded it as a separate Companion. |
| Actual audio transcription | FAIL | Both WAV attachments remained pending; no transcript appeared. |
| Review/edit transcript | BLOCKED | No transcript was produced. |
| Sunday in One Page recap | FAIL | Request was accepted but remained `Generating Recap`; main idea, references, takeaways, application, and factual accuracy could not be checked. |
| Five-day devotional plan | FAIL | Request stayed `Queued`; no generated days to review. |
| Seven-day devotional plan | FAIL | Request stayed `Queued`; no generated days to review. |
| Generated devotional Scripture, reading text, reflection, question, application, prayer | BLOCKED | Neither generated plan produced content; no reference or devotional-content validation is claimed. |
| Generated plan completion tracking and resume | BLOCKED | No generated day existed to complete or reopen. |
| Journal autosave and restart persistence | PASS | Short entry saved, survived force-stop/relaunch, and remained editable. |
| Journal edit/delete | PASS | Edited saved entry, confirmed deletion, and observed its removal. |
| Memory-card generation/practice/progress | BLOCKED | Recap/plan processing did not produce cards. Current backend practice endpoint cannot validate entered answers. |
| Existing Bible Study: Nehemiah 1 Quick Read | PASS | Live AI response generated and saved with chapter content. |
| Existing Bible Study: Go Deeper | PASS | Live AI response generated and saved. |
| Ask LUMA and conversation history | PASS | Submitted a short sermon question, received a new answer, and saw it in the conversation. |
| Daily devotional display | PASS | Production daily devotional with Scripture and reflection opened; a fresh Today devotional appeared the next day. The backend's generation mechanism was not separately forced. |
| Sermon-to-devotional generation | FAIL | Button was present and request attempted; production returned `Too Many Attempts.`; no generated devotional verified. |
| Seven-day and fourteen-day reading plans | PASS | Both plans opened. Seven-day completion changed 2/7 to 3/7 and back, with saved progress displayed. |
| Bible in 30 Days and assigned Scripture | PASS | Complete-canon metadata displayed 66 books / 1,189 chapters; expanding a day's readings and opening assigned Genesis 1 displayed actual WEB verses. All 1,189 assignments were not individually audited. |
| Notification preference persistence | PASS | Changed reminders, time to 08:15 and timezone to Asia/Kolkata; values persisted across restart. Restored original on/08:00/UTC preferences. Actual push delivery not tested. |
| Membership/entitlement labels | PASS | Premium Active and restore option displayed. Purchase, upgrade, cancellation and real restore transaction were not tested. |
| Loading/error/restart behavior | PASS | Queued/generating states and a production 429 error surfaced in UI; app restarted while jobs were pending. Jobs did not recover to completion. |
| Crash check | PASS | No `FATAL EXCEPTION` or `E/flutter` in the recent Samsung logcat after final build; earlier Bible reader blank screen was fixed and retested. |

## Previous failures and mobile fixes

- The 28 November production run moved image, WAV, recap, and devotional jobs to generic `failed` states. The 29-30 November run accepted new short inputs but left jobs pending overnight. This is **not** a successful OpenAI extraction, transcription, or generation retest.
- The earlier Android AAC `.m4a` was rejected by production file-type validation. The mobile recorder now emits mono 16 kHz WAV; production accepted it, though no transcript followed.
- A Bible reader layout constraint produced a blank/black reading view. Constrained the Read button and added a meaningful widget regression test. Standalone Genesis 1 and a reading-plan assigned Genesis 1 were both visible on the final Samsung build.
- Assigned chapter links now load the chapter automatically. The 30-day plan expands chapter assignments per day to avoid rendering 1,189 links at once.
- Added key-takeaways entry to the Companion editor, journal deletion, and the missing sermon-to-devotional action in the premium Sermon Study notes view. The action reached production but was rate-limited.

## Verification and build

- `flutter analyze`: PASS, no issues after mobile changes.
- `flutter test`: PASS, 24 tests including the Bible reader regression widget test. These use mocked responses and are not counted as production AI verification.
- `flutter build apk --debug --target-platform android-arm64 --build-number=2004 --dart-define=LUMA_API_ORIGIN=https://lumaword.app`: PASS.
- Final APK: [`build/app/outputs/flutter-apk/app-debug.apk`](build/app/outputs/flutter-apk/app-debug.apk), **88,170,259 bytes** (84.09 MiB).
- SHA-256: `86D4B2BD5CC3F434DB829EFAD285814FA3671CB83588C8E66C500795BA2321F2`.
- Final APK versionCode 2004 was installed on the Samsung and used for the assigned-reading, auth, design, and notification smoke checks.

## Evidence and outstanding backend work

Selected screenshots are in [`artifacts/qa-2026-11-29/`](artifacts/qa-2026-11-29/): written editor/detail `04`, `08`, `10`; camera and gallery `25`, `29`, `31`; audio `37`-`40`, `49`-`50`; AI `55`, `57`, `60`, `109`; journal `66`, `71`, `123`-`127`; reading `91`-`95`, `114`, `134`, `142`, `143`; pending jobs `138`; final designs/auth/settings `139`, `147`, `150`, `152`-`154`, `158`. Only selected non-sensitive captures are committed; temporary UI dumps and account screens are excluded.

The separate [backend follow-up](docs/SERMON_COMPANION_BACKEND_FOLLOWUP.md) gives the missing memory-card answer-validation contract and the processing investigation. No backend file was changed or deployed. Production queue-worker operation, OpenAI image extraction, transcription, recap, generated devotional content, memory-card answers, email delivery, and notification delivery remain unverified.
