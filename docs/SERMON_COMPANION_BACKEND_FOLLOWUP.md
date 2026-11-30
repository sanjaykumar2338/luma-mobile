# Sermon Companion backend follow-up

This document records production testing findings from 28-30 November 2026. The Laravel backend was inspected read-only and was not modified.

## Missing memory-card answer validation

The current authenticated routes are `GET /api/v1/sermon-companions/{id}/memory-cards` and `POST /api/v1/sermon-companion-memory-cards/{id}/practice`. The practice request accepts only a client-supplied `completed` boolean. The controller stores that boolean and increments `attempts` without checking any entered answer. The resource sends `correct_answers` to the client. On 30 November, a generated James 1:22 card was visible on the physical Samsung. Tapping its checkbox marked it complete without any answer entry; we then returned it to incomplete. The present flow cannot verify recall or reject a wrong answer.

Required backend changes:

1. Add an authenticated answer submission endpoint, for example `POST /api/v1/sermon-companion-memory-cards/{id}/answers`, authorized against the card's Companion owner.
2. Accept the user's answers for the blanks in order, validate their count and length, and compare them server side with normalized expected words. Define the normalization rule (case, punctuation, whitespace, and acceptable variants) in the contract.
3. Return per-blank correctness, an overall result, attempts, and completion state. Persist an attempt and update completion only from the server's result. The client should never be able to mark an incorrect attempt complete by sending a boolean.
4. Remove `correct_answers` from the ordinary card response. If answer reveal is desired, expose it through an explicit practice or reveal response with its own policy.
5. Add tests for ownership, malformed answers, correct and incorrect attempts, repeated attempts, answer reveal, and concurrent submissions. Document the exact JSON request and response before mobile integration.

## Live processing and generation failures

On 28 November, the production test Companion accepted two image uploads, one WAV audio upload, a recap request, and five-day and seven-day plan requests. All six jobs moved to `failed` during observation. The server exposed only generic processing errors: `Attachment processing failed. Please retry.`, `Recap generation failed. Please retry.`, and `Devotional generation failed. Please retry.`.

On 29 November, a new short written Companion, a camera photo plus two gallery images, and two short WAV uploads were accepted. Jobs remained pending overnight. On 30 November, the user confirmed that the production queue worker had resumed and pending jobs were cleared. The Samsung then displayed real extracted text from all three images, a generated recap, both devotional plans with Scripture and reflections, and a memory card. The two earlier WAV attachments failed with `RuntimeException: OpenAI did not return a transcript.`. The user reported that they contained the same 26.32-second PCM 16-bit, 16 kHz mono recording (842,284 bytes; mean -52.0 dB; peak -29.8 dB). Low level was a suspected cause, not a proven cause.

A fresh Samsung recording on 30 November used explicit Android microphone source, PCM 16-bit WAV at 16 kHz mono. Its duration was about 38 seconds, file size 1,239,084 bytes, average level about -28 dBFS and peak about -4 dBFS. The user confirmed audible speech during full on-device playback. Both direct recording upload and a separate Android Files upload of that fresh WAV reached `Awaiting Review` with actual transcripts. The text recognized the short James 1:22 sample but contained repeated and incorrect words (including `colon` in place of the intended reference). Audio transcription now succeeds on a clear sample, while accuracy still needs evaluation with a more varied spoken sample. Do not infer that the earlier failed files would transcribe successfully on retry.

The separate existing sermon-to-devotional endpoint returned `Too Many Attempts.` during the 30 November physical-device test. Inspect its rate-limit policy and server logs before retrying; this response does not establish whether generation would otherwise succeed.

The initial Android AAC recording had an `.m4a` extension, but local PHP `finfo` identified its container as `video/mp4`; the production `File::types(['mp3', 'm4a', 'wav', 'aac'])` rule rejected it. The mobile recorder now produces mono 16 kHz WAV, which the production endpoint accepted. WAV processing did not produce a transcript in either observation and needs server-side investigation.
