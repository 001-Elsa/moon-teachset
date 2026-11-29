///|
fn xor_task() -> @v.Task {
  {
    rules: ["or", "xor", "and", "left", "zero"],
    questions: ["00", "01", "10", "11"],
    labels: [
      ["0", "1", "1", "1"],
      ["0", "1", "1", "0"],
      ["0", "0", "0", "1"],
      ["0", "0", "1", "1"],
      ["0", "0", "0", "0"],
    ],
    target: "xor",
    allowed: ["11", "01", "10", "00"],
  }
}

///|
fn generous() -> @v.Limits {
  { max_items: 1000, max_combinations: 1000, max_steps: 100000, }
}

///|
test "pinned CP backend and re-verification, deterministic" {
  let t = xor_task()
  let lim = generous()
  let a = analyze(t, lim)
  guard a is Certified(c) else { fail("expected minimum") }
  assert_true(@v.verify(t, c, lim) is ValidMinimum(2))
  assert_true(analyze(t, lim) == a)
}

///|
test "external reversed indices canonicalize in allowed order; lower witnesses use same order" {
  let t = xor_task()
  let lim = generous()
  guard analyze_with(t, lim, Proposed([1, 0]))
    is Certified(MinimumLesson(lesson, lower)) else {
    fail("expected certified")
  }
  assert_true(lesson == [("11", "0"), ("01", "1")])
  assert_true(lower == ["zero", "or", "or", "or"])
  assert_true(analyze_with(t, lim, Proposed([0, 2])) is Certified(_))
}

///|
test "never accept a nonminimum, insufficient or malformed backend proposal" {
  for ids in [[0, 1, 2], [0], [1, 2], [0, 0], [-1], [100], []] {
    assert_true(
      analyze_with(xor_task(), generous(), Proposed(ids)) is Inconclusive,
    )
  }
}

///|
test "rival preferred when present and original indices respected" {
  let t = { ..xor_task(), allowed: ["01", "10", "00"], }
  let lim = generous()
  assert_true(analyze(t, lim) == Certified(@v.IndistinguishableRival("or")))
  assert_true(
    analyze({ ..t, allowed: [], }, lim) ==
    Certified(@v.IndistinguishableRival("or")),
  )
}

///|
test "k zero, k one with one empty lower tuple and multiclass labels" {
  let t : @v.Task = {
    rules: ["T"],
    target: "T",
    questions: [],
    allowed: [],
    labels: [[]],
  }
  let lim = generous()
  assert_true(
    analyze(t, { ..lim, max_combinations: 0, }) ==
    Certified(@v.MinimumLesson([], [])),
  )
  let one : @v.Task = {
    rules: ["a", "b", "c"],
    target: "b",
    questions: ["q"],
    allowed: ["q"],
    labels: [["blue"], ["red"], ["green"]],
  }
  assert_true(
    analyze(one, lim) == Certified(@v.MinimumLesson([("q", "red")], ["a"])),
  )
  assert_true(analyze(one, { ..lim, max_combinations: 0, }) is Inconclusive)
}

///|
test "invalid inputs distinct from exhausted budget" {
  let t = xor_task()
  let l = generous()
  assert_true(analyze({ ..t, target: "?", }, l) is InvalidInput(_))
  assert_true(analyze({ ..t, labels: [], }, l) is InvalidInput(_))
  assert_true(analyze({ ..t, allowed: ["01", "01"], }, l) is InvalidInput(_))
  assert_true(analyze(t, { ..l, max_steps: -1, }) is InvalidInput(_))
  assert_true(analyze(t, { ..l, max_items: 19, }) is Inconclusive)
  assert_true(analyze(t, { ..l, max_steps: 0, }) is Inconclusive)
  assert_true(analyze(t, { ..l, max_combinations: 3, }) is Inconclusive)
  assert_true(analyze(t, { ..l, max_combinations: 4, }) is Certified(_))
}

///|
test "global meter includes final verification at exact budget boundary" {
  let t : @v.Task = {
    rules: ["T"],
    questions: [],
    allowed: [],
    target: "T",
    labels: [[]],
  }
  let l = generous()
  // Initial validate costs 2, final verify costs another 2 plus one row check.
  assert_true(analyze(t, { ..l, max_steps: 4, }) is Inconclusive)
  assert_true(analyze(t, { ..l, max_steps: 5, }) is Certified(_))
}

///|
test "overlarge binomial witness volumes stop before building evidence" {
  let qs = Array::makei(64, i => "q\{i}")
  let t : @v.Task = {
    rules: ["t", "r"],
    questions: qs,
    allowed: qs,
    target: "t",
    labels: [Array::make(64, "yes"), Array::make(64, "no")],
  }
  assert_true(
    analyze_with(
      t,
      {
        max_steps: 2147483647,
        max_items: 2147483647,
        max_combinations: 2147483647,
      },
      Proposed(Array::makei(33, i => i)),
    )
    is Inconclusive,
  )
}
