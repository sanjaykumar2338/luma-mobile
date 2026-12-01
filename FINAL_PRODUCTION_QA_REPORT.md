# LUMA final production Android QA

## 1 December 2026 Android beta integration — latest assessment

**Device:** physical Samsung SM-E225F, Android 13, designated signed-in QA account. **API:** `https://lumaword.app`. **Backend contract:** deployed commit `efe29a7e4842907b5d85ac28753226f5df8af349`. No Laravel code or real purchase was changed or exercised.

**Beta assessment: LIMITED BETA, not release ready.** The new server-scored memory practice passed incorrect and correct attempts and persisted after restart. A fresh audible WAV reached production transcription, but the text repeated the James 1:22 reference and inserted unrelated words. The user confirmed the speech was audible and identified “Jame 1:22” among other spoken words, but did not provide a full verbatim script, so a complete word error rate cannot be calculated. Sermon-to-devotional generation was stopped by the QA account's daily limit; saved-result reuse and a live 429 retry delay remain unverified. Registration needs a separate designated test address.

`PASS` means observed on the Samsung against production, including the indicated prior run where specified. `BLOCKED` means the requested live behavior could not be observed. Local mocked tests are reported separately and never counted as live AI verification.

| Feature | Result | Physical evidence and limits |
| --- | --- | --- |
| Install, launch, authenticated dashboard and navigation | PASS | ARM64 versionCode 2010 installed and launched; Today, More, Companion and Sermon Study loaded from production. |
| Seven premium reference designs | PASS | Prior physical run inspected Welcome, Today, New Study, Sermon Study, Scripture, Reflect and Plans; current Today/Companion/Study remained visually intact. No pixel-perfect image diff. |
| Registration | BLOCKED | The existing signed-in account is designated for QA; no second designated email was supplied for a new registration. Login/logout passed on the previous physical run. |
| Written sermon notes and editing | PASS | Prior physical creation/edit/reopen; source notes appeared intact in the current final APK. |
| Camera, multiple gallery images, OpenAI extraction, corrected notes | PASS | Three real image extraction results and corrected notes verified on the prior production Samsung run; current build did not re-upload them. |
| Audio permission, level, duration, pause/resume/stop | PASS | Fresh Samsung WAV recorded with microphone permission; live meter, 52-second duration, pause, resume and stop observed. No gain adjustment. |
| Full playback, language selection and upload | PASS | Full in-app playback completed; user confirmed audible speech. English selected in the UI, one fresh WAV uploaded, and production advanced queued to awaiting review. Automatic detection is the default; optional field serialization has a local regression test. |
| Actual transcription | FAIL | Production returned nonempty text, but repeatedly rendered “James … column twenty-two” and inserted unrelated words. User confirmed “Jame 1:22” was spoken among other words. Exact full script unavailable for a word-by-word score. |
| Existing audio file upload | PASS | Prior physical Samsung run selected and uploaded a separate fresh WAV through Android Files and received a production transcript; not repeated after the final build. |
| Transcript review and correction | PASS | Current raw transcript stayed visible; a corrected James 1:22 note saved separately. |
| Sunday in One Page | PASS | Existing production recap reopened with main idea, summary, points, takeaways, applications and questions relevant to the short James 1:22 notes. |
| Five-day and seven-day generation | PASS | Both real production plans generated in the prior run and reopened in the final APK. A new generation was avoided while auditing saved plans. |
| All 12 plan days: Scripture, reflection, question, application and prayer | PASS | Each of five and seven days inspected on Samsung. All reference James 1:22, display its WEB text, and relate to action, service or neighbors from the source notes. The repeated reference and similar themes reduce variety; no invented sermon event was observed. |
| Day completion, progress and restart | PASS | Five-day 1/5 and seven-day 1/7 displayed after force-stop, relaunch and final APK install. Switching plans no longer carries an expanded day into the other plan. |
| Memory incorrect answer and retry | PASS | Production scored one wrong blank incorrect and four correct; corrected first word completed on the next attempt. No client boolean completion request. |
| Memory verse reveal and persistence | PASS | Full James 1:22 text appeared only after server completion and remained after restart and APK install. |
| Journal autosave and persistence | PASS | Prior physical run saved, edited, restarted and reopened a short entry; not repeated in versionCode 2010. |
| Sermon-to-devotional new generation | BLOCKED | Proverbs 3:5–6 test sermon returned the account's daily generation-limit message. A completed sermon lacking a usable reference returned a specific validation message. Entitlement was respected. |
| Saved sermon devotional reuse and duplicate-generation prevention | BLOCKED | No eligible saved devotional was confirmed in this QA account during the current run. The `meta.reused` UI path is implemented; 429 retry delay passed a local contract test only. |
| Bible Study, Quick Read, Go Deeper, Ask LUMA, daily devotional | PASS | Real production responses observed in prior physical run; current Sermon Study loaded. No fresh AI calls for these regressions. |
| Bible in 30 Days | PASS | Prior physical run opened an assigned WEB Genesis chapter; current code path unchanged. |
| Notifications and membership | PASS | Prior physical run verified preference persistence, Premium Active and restore control. Push delivery and purchase not tested. |
| Loading states, validation, crashes | PASS | Queued/awaiting-review, answer feedback, daily-limit and missing-reference messages observed. No fatal or Flutter error in sampled final-device log. Offline and live 429 behavior remain unexercised. |

### Final build and automated checks

- `flutter analyze`: **PASS**, no issues.
- `flutter test`: **PASS**, 33 tests. Added coverage for ordered memory answers, hidden verse and per-blank feedback parsing, optional multipart audio language, and 429 retry delay. These use local mock responses.
- `flutter build apk --debug --target-platform android-arm64 --build-number=2010 --dart-define=LUMA_API_ORIGIN=https://lumaword.app`: **PASS**.
- APK: [`build/app/outputs/flutter-apk/app-debug.apk`](build/app/outputs/flutter-apk/app-debug.apk), versionName `0.1.0`, versionCode `2010`, 88,190,067 bytes.
- SHA-256: `01C85B92B5079D8BB058166DD6D111B0169E78CD1B1893281DD05E1C73110806`.
- Selected 1 December physical screenshots: [`artifacts/qa-2026-12-01/`](artifacts/qa-2026-12-01/) contains wrong-answer feedback, revealed verse, day content, recorder, pause/playback, returned transcript and final-build plan/memory state. No private WAV, token or raw UI dump is committed.
- The fresh recording/transcription ran on versionCode 2009 before a plan-expansion-only fix. VersionCode 2010 was installed and smoke-tested for Today, Companion, saved memory/progress and plan switching.

### Historical 28–30 November report

**Test window:** 28–30 November 2026

**Device:** Samsung SM-E225F, Android 13, physical device

**Backend:** `https://lumaword.app`

**Account:** designated production test account; credentials omitted

**Mobile implementation commit:** `e559d285c6f744487365ad72b6ea25c5549101b2` (includes preceding `819d344220286d9f9870ea1e16f26af9e4cbf9c8`)

## Release recommendation

**FAIL — do not declare the full Sermon Companion release ready.** Production now returns actual image extraction, recap, five-day and seven-day devotional content, memory cards, and transcripts for a fresh audible WAV. The memory-card checkbox still marks a card complete without an answer because the backend has no answer-validation endpoint. The fresh transcripts contain recognizable speech but repeated and incorrect words. The separate existing sermon-to-devotional request previously returned `Too Many Attempts.`. A full Scripture/content audit of every generated day and a final-build pause/resume check also remain open.

`PASS` below means an observed physical Samsung result against production unless the row says otherwise. The 29 local Flutter tests use synthetic or mocked data and are not counted as live OpenAI verification.

## Feature results

| Feature | Result | Evidence and limit |
| --- | --- | --- |
| Latest ARM64 APK, production connection, launch | PASS | VersionCode 2008 installed; production Today and Companion content loaded after force-stop/relaunch. |
| Premium Welcome, Today, New Study, Sermon Study, Scripture, Reflect, Plans designs and navigation | PASS | Seven reference areas inspected on Samsung; qualitative layout review, no pixel-perfect diff. Final Today and Companion still render. |
| Login, logout, session and profile | PASS | Designated account signed out/in, survived restart; temporary profile edit saved and restored during prior device run. |
| Written notes and key-takeaways editor | PASS | Short James 1:22 study created, edited and reopened. Key-takeaways control is available; its own saved value was not separately checked. |
| Camera note capture and original image | PASS | Samsung camera captured a physical non-sensitive James 1:22 note; original attachment remained visible. |
| Multiple gallery images and original attachments | PASS | Two separate short test images selected together and preserved beside the camera image. |
| Actual OpenAI image extraction | PASS | Three production attachments returned extracted text. Camera text included James 1:22 and “Be doers of the word”; each gallery sample returned its respective short line. |
| Review and correct extracted notes | PASS | Entered and saved corrected notes on the photo Companion; reopened status and saved text were visible. Original extracted attachment text remained available. |
| Microphone permission and recording | PASS | Permission was granted on the physical device. Fresh user-spoken WAV recorded through explicit Android microphone source. Denied-permission UI path was not exercised again. |
| Real-time level and duration | PASS | Final recorder showed a live dBFS meter and running timer; fresh WAV measured 38.72 seconds, 16 kHz mono, 16-bit PCM, 1,239,084 bytes, about −28 dBFS average and −4 dBFS peak. No automatic gain change was applied. |
| Pause/resume/stop | BLOCKED | Pause/resume/stop passed a prior Samsung run. Fresh successful sample and final build exercised start/stop; a separate final-build pause/resume check awaits the requested live spoken sample. |
| Playback before upload | PASS | Native in-app playback ran to completion and displayed “Playback checked”; user confirmed speech was clearly audible. Save required full playback. |
| Delete audio and record-again control | PASS | Selected test audio was deleted from the draft and controls returned to their empty state. Record-again control is visible; its full new-recording transition was not separately exercised. |
| Quiet-recording warning | BLOCKED | WAV analysis and warning logic passed local synthetic silence/loudness tests. A deliberately silent physical recording was avoided as requested; the warning was not triggered on the clear live sample. |
| Direct recorded WAV upload and actual transcription | PASS | Production accepted the fresh recording; attachment reached `Awaiting Review` and displayed returned speech text. Accuracy is limited: short reference words were repeated or rendered as “colon.” |
| Android Files WAV upload and actual transcription | PASS | Selected the fresh WAV from Android Files as a separate Companion, previewed it, uploaded it, and saw a real returned transcript. The two older low-volume failed recordings were not reused. |
| Review/edit transcribed text | PASS | Saved a short corrected James 1:22 note on the recorded-audio Companion; it reopened as confirmed notes. |
| Transcription failure guidance | PASS | Earlier failed audio attachment displays a concrete new-recording/preview instruction in the final APK. The old generic duplicate banner was removed. |
| Duplicate upload prevention | BLOCKED | Save is disabled and guarded while busy; uploaded attachments are removed from a draft’s retry set. Concurrent duplicate taps and ambiguous server-accepted/network-lost retries were not stress-tested in production. |
| Sunday in One Page | PASS | Production generated main idea, summary, supporting points, takeaways, applications, and reflection questions that matched the short James 1:22 notes. Mobile view now renders the backend’s actual field names. The recap schema has no dedicated `supporting_scripture` field. |
| Five-day devotional generation | PASS | Five generated day titles and a real day-one Scripture, reflection, question, application and prayer displayed. |
| Seven-day devotional generation | PASS | Seven generated day titles and a real day-one Scripture, reflection, question, application and prayer displayed. |
| Generated Scripture and devotional content across all days | BLOCKED | James 1:22 day one was checked in both plans against the source note and actual verse text; every paragraph and reference across the remaining ten days was not individually audited. No claim of full reference accuracy is made. |
| Devotional completion, progress, restart/resume | PASS | Completed five-day plan day one, force-stopped/relaunched, reopened the Companion and saw day one `Completed` and plan progress `1/5`; seven-day plan showed `0/7`. |
| Journal autosave, edit, restart persistence and delete | PASS | Short reflection saved and survived restart in the current run; prior run exercised edit and delete. |
| Scripture memory card generation | PASS | Production generated a James 1:22 verse card with the expected Bible text. |
| Fill-in-the-blank answer practice | FAIL | The UI offers only a checkbox. A card was marked complete without entering any answer, then restored to incomplete. The server accepts a client boolean and returns `correct_answers`; incorrect answers cannot be checked securely. |
| Existing Bible Study Quick Read and Go Deeper | PASS | Actual Nehemiah 1 Quick Read and Go Deeper results were generated on this Samsung in the prior production run; current changes did not touch that API flow. |
| Ask LUMA and conversation history | PASS | Short production question returned a new answer and remained in the conversation in the prior run. |
| Daily devotional | PASS | Production devotional with Scripture and reflection displayed; a fresh Today devotional appeared the next day. No additional paid generation was triggered for this regression. |
| Existing sermon-to-devotional action | FAIL | Prior live request reached production but returned `Too Many Attempts.`; no successful sermon-to-devotional result verified. |
| Bible in 30 Days and assigned reading | PASS | Complete-canon metadata showed 66 books / 1,189 chapters; assigned Genesis 1 opened actual WEB text on the physical device. |
| Notifications and membership | PASS | Reminder toggles, time and timezone persisted across restart in prior run and were restored; Premium Active label and restore option displayed. Push delivery and real purchase/restore were not tested. |
| API errors, loading, restart, crashes | PASS | Queued, generating, extraction, and completion states appeared; audio failure guidance and prior 429 surfaced. No recent Android `FATAL EXCEPTION` or `E/flutter` was observed. This does not certify every network failure case. |

## Previous failures and fixes

- On 28 November, image, WAV, recap and devotional jobs failed with generic messages. On 29 November, new jobs stayed pending overnight. The user reports the production worker resumed and pending jobs reached zero on 30 November; the Samsung independently displayed actual image, recap, plan and memory content afterward. The worker process itself was not inspected by this mobile QA.
- The two earlier failed audio attachments contained the same 26.32-second low-level WAV, according to supplied diagnostics. Production reported `RuntimeException: OpenAI did not return a transcript.` Low level was suspected, not proven as the cause. A fresh, audibly reviewed and stronger Samsung recording transcribed successfully through both upload paths; the returned wording still needs accuracy work.
- The mobile Companion now fetches full detail when reopened, including completed plans. Recap rendering uses the backend’s `summary`, `supporting_points`, `applications` and `reflection_questions` fields. Plan cards show completed-day counts and refresh them after completion.
- The recorder now shows level and duration, analyzes PCM WAV level without boosting it, requires full playback before upload, supports delete/record again, guides quiet recordings and failed transcription, and guards a busy save. Android native `MediaPlayer` provides local preview.
- Prior fixes to the Bible reader, assigned Scripture opening, written notes, journal deletion and premium navigation remained in the installed build.

## Build and verification

- `flutter analyze`: **PASS**, no issues.
- `flutter test`: **PASS**, 29 tests, including PCM quiet/loud analysis, generated-plan progress, failed-audio guidance and Bible reader regression. These tests are local; the live results are listed above.
- `flutter build apk --debug --target-platform android-arm64 --build-number=2008 --dart-define=LUMA_API_ORIGIN=https://lumaword.app`: **PASS**.
- Final installed APK: [`build/app/outputs/flutter-apk/app-debug.apk`](build/app/outputs/flutter-apk/app-debug.apk), **88,182,407 bytes** (84.10 MiB).
- SHA-256: `F68C5234DBE72652894A630C21266A1EAAD2FF1204E133632FCD5E52742F2517`.
- VersionCode 2008 was installed and launched on the Samsung. Final-build smoke checked Today, Companion, completed-plan progress, selected-file level display, delete audio and failed-transcription guidance. The direct and file-upload transcript tests used versionCode 2005 before the later display-only changes.

## Evidence and backend follow-up

Selected physical screenshots are in [`artifacts/qa-2026-11-30/`](artifacts/qa-2026-11-30/): camera/gallery extraction `01`–`02`; recap and plans `04`–`11`, `39`; level, playback, upload and transcript `16`, `18`–`22`, `25`, `30`, `40`–`41`; journal `32`–`33`; memory card and unchecked-answer defect `34`, `36`; final Today `38`; failure guidance `43`. The [previous run’s selected captures](artifacts/qa-2026-11-29/) cover premium designs, reading plans, notifications and existing AI. Raw UI dumps, credentials and audio files are not committed.

The [backend follow-up](docs/SERMON_COMPANION_BACKEND_FOLLOWUP.md) specifies the missing memory-card answer-validation endpoint and records the previous exact audio error and new successful sample metadata. No Laravel code, OpenAI model, or API credential was changed or deployed. Release readiness still requires server-side memory answer validation, a better transcription accuracy check, full generated-day content audit, and resolution of the separate sermon-to-devotional 429.
