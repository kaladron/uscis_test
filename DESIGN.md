# DESIGN.md

Product design, pedagogical principles, grading philosophy, and privacy architecture for `uscis_test`.

## 1. Purpose & Independence

- Independent, open-source, ad-free study app for the **U.S. Naturalization Civics Test** (Android package `com.raspberryginger.uscis_test`).
- **Not affiliated with, endorsed by, or representing** U.S. Citizenship and Immigration Services (USCIS) or the U.S. government.
- Official study materials and government data are sourced from and linked to:
  - USCIS Citizenship Resource Center: <https://www.uscis.gov/citizenship/find-study-materials-and-resources>
  - U.S. House of Representatives: <https://clerk.house.gov>
  - U.S. Senate: <https://www.senate.gov>
- The app surfaces an in-app data-freshness date (`dataDate`) so learners know how recently officials data was verified.

## 2. Pedagogical Approach

Naturalization applicants are preparing for a high-stakes, unaided **oral** interview — not casual multiple-choice trivia. The app is designed around evidence-based learning principles while staying flexible for both intensive crammers and multi-week learners.

### Oral Free Recall (Testing Effect & Production Effect)
- Competing apps train *recognition* (multiple choice) or passive rereading (flashcards).
- The real USCIS exam requires *unaided oral recall*. Speaking answers aloud strengthens memory traces and matches the modality of the interview (transfer-appropriate processing).

### Three Complementary Study Modes
1. **Review:** Browse official questions and answers at zero pressure, with search, topic filtering, starring, and optional TTS playback for non-name items.
2. **Practice Drills:**
   - **Working set of 7 questions, shuffled across all topics by default.** A pool of 7 keeps missed items circulating tightly while still providing enough separation to prevent short-term echo. Interleaving across all topics prevents earlier sections from decaying and ensures learners who master only part of the bank hold balanced coverage across the whole test.
   - **Flexible guidance, never lock-in:** Optional *Study by Topic*, *Quick 5* micro-sessions, and *Tricky Questions* filters help guide study without forcing one rigid schedule. Intensive learners can grind straight through; steady learners can chip away daily.
   - **No back-to-back repeats:** Avoid selecting the immediately preceding question (preferring at least a 2–3 question gap when enough items remain) so mastery measures genuine retrieval rather than phonological short-term memory.
   - **3× consecutive mastery:** A question moves to Mastered after 3 consecutive clean recalls. A genuine content miss at `1×` or `2×` resets that question to `0×`, reflecting the unforgiving nature of the live exam.
   - **Active correction:** After a genuine miss or *"Show Answer"*, gently invite the learner to say the official answer aloud once (no streak credit, skippable) to reinforce encoding before moving on.
3. **Oral Exam Simulation:** Voice-driven mock interview mirroring official question counts, pass thresholds, and early-stop rules. Reserved for when learners feel ready — the app does not push premature mock exams on unseen questions.

### Long-Term Retention (Spaced Refresher)
- Initial **3× working-set mastery** stays unblocked so learners can finish studying in a single intensive weekend if they wish.
- Mastered items later resurface on expanding intervals (`1d → 3d → 7d → 14d`), prioritized ahead of an optional interview date, to counter the forgetting curve.
- **When a spaced refresher is missed:**
  1. Apply the same voice/STT **grace retry** first so recognizer glitches never penalize the learner.
  2. On a genuine content miss, return the item to active practice at `0×` (resetting its refresher interval to `1d`) and trigger active correction.
  3. Frame it warmly: *"Good catch before your interview — moved back to Practice for a quick refresh."*
  4. Never revoke earned milestone celebrations, while keeping the live mastery count honest so readiness indicators remain trustworthy.

### Dignified Encouragement (No Dark Patterns)
- Favor calm, grounded progress cues: inline 3-step mastery dots (`○ ○ ○` → `● ● ●`), topic mastery bars, weekly consistency (*"Practiced N days this week"*), an **Exam Readiness** summary based on strict mock passes, dismissible milestone screens, and optional local interview-countdown pace, opt-in reminders, and home screen widgets.
- Explicitly avoid punitive broken-streak guilt, XP, gems, hearts, and leaderboards.

## 3. Strict-by-Design Oral Grading & Gentle Mismatch UX

Although the official *USCIS Test Scoring Guidelines* give examiners discretion to accept paraphrased answers, scrutiny in live interviews is uneven — applicants of color and non-native English speakers can face less tolerant examiners who reject vague or hesitant phrasing. Oral grading therefore enforces **exact, ordered matching** against official USCIS phrasing so learners build unambiguous, examiner-proof confidence rather than false confidence from lenient scoring.

**Decision rule for future changes:** Only accept a relaxed match when we are highly confident the learner knows and spoke the official answer and the mismatch is purely a speech-recognition artifact — never to excuse weak recall or imprecise phrasing.

### Hard Grading Invariants
- **Never add a loose bag-of-words fallback:** Unordered keyword matching passes garbled or factually inverted statements (e.g., swapping who has a constitutional power) and lets scattered buzzwords substitute for a coherent spoken answer.
- **Never raise Levenshtein edit distance above `1`, and never apply fuzzy matching to numbers or `<4`-character tokens:** Even edit distance `1` on numbers or short words turns wrong facts into false passes (`"9"` passing `"6"`, `"1786"` passing `"1787"`, `"war"` passing `"law"`), while edit distance `2` conflates distinct civics terms (`"American"` vs. `"African"`, `"Senate"` vs. `"State"`).
- **Normalize numbers, spoken years, ordinals, and Roman numerals to canonical digits on both sides before matching:** Speech recognizers inconsistently emit words or digits (`"twenty-seven"` vs. `"27"`, `"seventeen eighty-seven"` vs. `"1787"`, `"fourth"` vs. `"4th"`, `"World War II"` vs. `"World War 2"`). Canonicalizing both the official answer and the transcript removes pure formatting mismatches while zero-tolerance matching on digits still strictly rejects wrong numbers.
- **Never strip conversational preambles (e.g., `"I think..."`, `"the answer is..."`); strip only pure verbal hesitations (`um`, `uh`, `uhm`):** Hedging phrases project uncertainty in an oral interview and train hesitant habits, whereas brief hesitations are involuntary speech fillers that STT transcribes literally even when the answer itself is exact.
- **Never strip negation words (`not`, `no`, `don't`, `never`):** Treating negations as stopwords inverts meaning and lets factually opposite statements pass as correct (e.g., *"no one is above the law"*).
- **Use speech-recognizer alternates only for words and proper names; grade numbers and dates strictly against the top-1 transcript:** Recognizers routinely place acoustically similar numbers in alternates (`15`/`50`, `13`/`30`, `1787`/`1789`), which would let genuinely wrong numeric facts pass; word and name alternates safely recover harmless transcription misses without relaxing factual accuracy.
- **Limit phonetic homophone matching strictly to proper names (never numbers or civics concepts):** On-device STT frequently misspells unfamiliar official or historical names (e.g., *"Gresham"* vs. *"Grisham"*), whereas phonetic matching on civics terms or numbers risks accepting wrong concepts.

### Gentle Mismatch UX
Strict grading is always paired with calm, non-punitive feedback — especially where accents and unfamiliar proper names trip up speech recognition:

- Display a calm *"I heard: ..."* card with a **grace retry** before resetting a `1×` or `2×` streak on voice input.
- Offer 1-tap actions: **Try speaking again**, **Type your answer** (same strict grading; supports quiet environments, tricky names, and speech/hearing accessibility), and **Show answer** (resets streak).
- Offer **Skip** (without resetting streak) **only** on proper-name questions.
- **Never** offer TTS *"Hear pronunciation"* for proper names, since synthesized voices can mispronounce unusual names.

## 4. Privacy, Offline & Transparency Architecture

- **100% offline on Android (`minSdk 31`, zero `INTERNET` permission):** No ads, no analytics or tracking, no backend server, no crash telemetry, no Play Core or push SDKs.
- **Self-contained assets:** Bundle fonts and resources locally; never load runtime CDN fonts (e.g., `google_fonts`).
- **Minimal permissions:** `RECORD_AUDIO` is the sole baseline Android permission (using on-device speech recognition). The only optional runtime permission is `POST_NOTIFICATIONS`, requested strictly when a user opts into local study reminders (scheduled with inexact local alarms).
- **Web/PWA transparency:** Keep the Web/PWA static-only with its own privacy notice explaining that browser Web Speech APIs may send audio to cloud services, highlighting typed input as the private alternative.
- **Voluntary AI-imagery disclosure:** Include a voluntary in-app credit/disclosure whenever AI-generated imagery is used.

## 5. Civics Test Versioning & 2008 Sunset Policy

- **Active default:** New installs default to the **2025 civics test** (128 questions), which applies to applicants who filed Form N-400 on or after October 20, 2025.
- **Legacy preservation:** Upgrading installs with existing un-namespaced study data automatically migrate to `2008.*` and remain on the **2008 civics test** (100 questions) until the learner chooses to switch. Progress, working sets, and starred questions are stored separately per test version so switching never mixes state.
- **2008 sunset criterion:** Retire the 2008 bank only after USCIS publishes an official retirement / Federal Register notice ending eligibility for 2008 interviews, plus a reasonable grace window for remaining applicants.
- **2008 turndown checklist:**
  1. Delete `lib/data/2008.json` (and any `2008_es.json` if present) and regenerate `lib/data/question.g.dart`.
  2. Remove the 2008/2025 version selector and any one-time version upgrade prompt.
  3. Bump `prefsSchemaVersion` to delete remaining un-namespaced legacy and `2008.*` study keys (switching any remaining 2008 users to 2025), and remove the `v0 → v1` legacy-to-`2008.*` migration and old `"Virgin Islands"` region-key fixup while keeping `prefsSchemaVersion` and `2025.*` namespacing for future schema changes.
  4. Remove 2008-specific test cases and update documentation.
