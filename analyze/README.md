# 001-Elsa/teachset 0.2.0

`analyze(task, limits)` reads one complete prediction table and returns one of three outcomes:

- `Certified(MinimumLesson(lesson, witnesses))`: `lesson` is a shortest sequence of allowed question IDs and the target's own labels. Among lessons of that length, it is the first combination in the declared order of `allowed`.
- `Certified(IndistinguishableRival(id))`: rule `id` gives the target's label on every allowed question, so no lesson from this pool can separate them.
- `InvalidInput(reason)` for a malformed table or a negative limit, and `Inconclusive` when the shared work budget runs out before either result is proved.

There is no follow-up question, no hypothesis to accept or reject, and no candidate submission API. A certificate is emitted only after `001-Elsa/teachverify.verify` accepts it against the original table. Running out of budget is not a claim that no lesson exists.

## Dependencies

The module imports `001-Elsa/teachverify@0.1.0`, resolved by the parent `moon.work` to `../verify`. It does not import or vendor a solver. From this directory:

```sh
export PATH="$HOME/.moon/bin:$PATH"
moon check . -d && moon test . -d
```

## How a lesson is chosen

Structural validation is delegated to the verifier. The analyzer then rebuilds the allowed columns in their declared order and charges the same successful validation cost again: `1 + |rules| + |questions| + |allowed|`. A table with only the target row yields an empty lesson.

If any other row matches the target on all allowed questions, that row's ID is returned. The scan follows declared rule order and stops at the first such row. Otherwise every width from 1 through the number of allowed questions is examined. A width is the lexicographic sequence of strictly increasing allowed indexes. The first selection that makes every rival disagree on at least one selected question is the lesson. Shorter widths have already failed, so the length is minimum for this table. The labels in the lesson are copied from the target row; they are not supplied by the caller.

For a lesson of length `k > 0`, the analyzer emits one rival ID for every increasing `(k - 1)`-tuple of allowed positions. Each ID is the first rival, in declared row order, that still agrees with the target on that tuple. The final verifier checks the lesson and those witnesses independently. `k = 1` has exactly one empty tuple. The binomial count uses the smaller arm and stops when the witness list cannot fit `max_combinations`, `max_items`, or the remaining step budget.

## Budget

`max_steps` is one shared structural fuel for validation, table scanning, combination walking, witness generation, and final verification. It is not reset between stages and is neither milliseconds nor a byte cap. `max_items` limits structural arrays and generated witnesses. `max_combinations` limits the lower-bound tuples, including the single empty tuple of a one-question lesson. Callers parsing untrusted files should apply a byte limit before decoding.

The search only walks combinations of this table's allowed indexes. It does not construct a reusable optimizer, accept an externally proposed index list, or turn a partial result into a proof.
