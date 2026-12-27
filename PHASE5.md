# Adaptive translation practice

Start a new set after updating both the Node backend and the Flutter web application.
Look under Statistics → Translation progress in the corresponding language direction.
The estimate covers translation only. It is an experimental learning aid and has no certification value.
The model rates six skills on a 0–4 scale during normal answer checking. Its judgements
can vary. Use the existing challenge button to request a reassessment of a practice answer.

## Readiness

The latest 50 independent, rated translations at the chosen task level in that direction
must span 10 local calendar days and at least four subjects. Choose enough subjects in Practice.
An average of 85% with at least 70% in every skill unlocks a 15-item assessment.
These are adjustable product assumptions. The date filter on the other statistics
does not restrict this window. A separate rolling four-week view includes all levels.
Mistakes per 100 words use Write records. Vocabulary is cumulative within a direction.

History without scores stays visible but cannot establish readiness.
Normalise prompts for duplicate detection. Hints, similar exercises, repeated
answers, single-word recall and unreliable ratings do not qualify.
A1 teaching cards are preserved. A1 sentence tasks count when answered independently.
From A2, a five-item set can include up to three harder tasks. Their ratings belong
to the harder level. Turn off adaptive practice in Statistics to keep a fixed level.
C2 has no higher target. The level labels for Latin are approximate.

## Assessment

Uses the connected ChatGPT plan. Each batch generates five questions across the
six subject areas, independent of daily subject preferences. Normally three batches
and fifteen evaluations are needed. Invalid items may require additional requests.
No hints, retries or solutions during the assessment. Return via Statistics to resume.
Submitted progress and generated tasks are saved in the existing account history.
Raw answers are not saved. Feedback is available at the end for the current sitting.
Results are kept separate from ordinary practice totals. Passing requires 75% weighted
quality and 70% in meaning. Move up explicitly or stay at the current level.
Switching levels affects new sets. Keep using the same host and account.

## Local verification

From the repository root run

    (cd functions && npm test)
    flutter analyze
    flutter test
    flutter build web --no-web-resources-cdn

The new tests use synthetic records and mock grading. They require no live subscription.
For an end-to-end check, record the old practice count, submit a new unassisted
translation, and check its skill breakdown. Reload and verify the same count.
Check that a hinted answer advances ordinary statistics without changing readiness.
Switch courses and verify separate results. Review a small sample of real answers
with a teacher before treating the thresholds as calibrated.
