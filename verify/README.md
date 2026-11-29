# 001-Elsa/teachverify 0.1.0

Standalone MoonBit verifier for explicit finite teaching tables. No solver or third-party module required. To check only this package in a workspace: `moon check . -d && moon test . -d`.

`verify(task, certificate, limits)` checks the claim against the supplied table; a certificate is not a task identity or a cached verdict. All strings, including labels, are opaque and compared by equality. IDs must be unique within each of `rules`, `questions`, and `allowed`. `allowed` must be a subset of `questions`. Different rule IDs may predict identically. Empty string is a valid ID or label, not a missing-value marker. Ragged tables are invalid. Call `validate_task(task, limits)` for structure only: `TaskValid` is *not* a teaching conclusion.

A `MinimumLesson(lesson, witnesses)` lists pairs of allowed question IDs and target labels. Every non-target rule must disagree on some lesson question. For k > 0, the verifier enumerates all size k−1 subsets of the allowed positions in lexicographic index order and checks that the corresponding rival ID agrees with the target throughout that subset. This rules out all shorter lessons as well, since a shorter sufficient lesson could be extended without losing sufficiency. Missing or additional witnesses are invalid. A one-item lesson requires exactly one non-target witness for the empty subset. A zero-item lesson requires zero rivals and zero witnesses. `IndistinguishableRival(id)` must identify a non-target rule agreeing on every allowed item.

`next_combination(indices, n)` advances an existing strictly increasing index tuple, mutating it only if a successor exists. Seed with `[0, ..., width-1]`. It is a convenience for trusted generators, not input validation.

## Limits

- `max_items` bounds each structural input array's length and also bounds the rectangular table's total label cells. The certificate's lesson and witness arrays are each bounded separately (not added together). This counts logical items, not serialized bytes.
- `max_combinations` bounds the number of lower-bound combinations verified, including the singleton empty combination for a one-item lesson. Rival and zero-item certificates require no combinations. No binomial coefficient is materialized.
- `max_steps` counts structural work, shared by all stages in one `verify` call. Successful task validation takes `1 + rules.length + questions.length + allowed.length` steps. Each lesson item, rule scan, examined label, lower witness, and combination initialization/advance work are charged. It is neither a time limit nor a bound on string bytes. Callers parsing externally supplied documents should impose a byte limit at the boundary.
- Nonnegative limits are required. Reaching a limit before the claim can be resolved gives `Inconclusive` (`TaskInconclusive` for structure only), never success or a mathematical impossibility result. Invalid diagnostics use zero-based positions. No mutation of the task or certificate occurs during verification.
