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
  { max_items: 1000, max_combinations: 1000, max_steps: 100000 }
}

///|
test "shortest allowed-order lesson, then the same answer again" {
  let t = xor_task()
  let lim = generous()
  guard analyze(t, lim) is Certified(MinimumLesson(lesson, lower)) else {
    fail("expected minimum")
  }
  assert_true(lesson == [("11", "0"), ("01", "1")])
  assert_true(lower == ["zero", "or", "or", "or"])
  assert_true(analyze(t, lim) == Certified(@v.MinimumLesson(lesson, lower)))
}

///|
test "a rival that matches on every allowed question is returned as-is" {
  let t = { ..xor_task(), allowed: ["01", "10", "00"] }
  let lim = generous()
  assert_true(analyze(t, lim) == Certified(@v.IndistinguishableRival("or")))
  assert_true(
    analyze({ ..t, allowed: [] }, lim) ==
    Certified(@v.IndistinguishableRival("or")),
  )
}

///|
test "one rule needs no lesson; one disagreement needs one question" {
  let t : @v.Task = {
    rules: ["T"],
    target: "T",
    questions: [],
    allowed: [],
    labels: [[]],
  }
  let lim = generous()
  assert_true(
    analyze(t, { ..lim, max_combinations: 0 }) ==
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
  assert_true(analyze(one, { ..lim, max_combinations: 0 }) is Inconclusive)
}

///|
test "invalid tables stay distinct from an exhausted budget" {
  let t = xor_task()
  let l = generous()
  assert_true(analyze({ ..t, target: "?" }, l) is InvalidInput(_))
  assert_true(analyze({ ..t, labels: [] }, l) is InvalidInput(_))
  assert_true(analyze({ ..t, allowed: ["01", "01"] }, l) is InvalidInput(_))
  assert_true(analyze(t, { ..l, max_steps: -1 }) is InvalidInput(_))
  assert_true(analyze(t, { ..l, max_items: 19 }) is Inconclusive)
  assert_true(analyze(t, { ..l, max_steps: 0 }) is Inconclusive)
  assert_true(analyze(t, { ..l, max_combinations: 3 }) is Inconclusive)
  assert_true(analyze(t, { ..l, max_combinations: 4 }) is Certified(_))
}

///|
test "the shared meter includes the final verification" {
  let t : @v.Task = {
    rules: ["T"],
    questions: [],
    allowed: [],
    target: "T",
    labels: [[]],
  }
  let l = generous()
  // Initial validation costs 2. Final verification costs another 2 plus one row check.
  assert_true(analyze(t, { ..l, max_steps: 4 }) is Inconclusive)
  assert_true(analyze(t, { ..l, max_steps: 5 }) is Certified(_))
}

///|
test "equal lengths keep the earliest allowed-index combination" {
  let t : @v.Task = {
    rules: ["t", "left", "right"],
    questions: ["p", "q"],
    labels: [["1", "1"], ["0", "1"], ["1", "0"]],
    target: "t",
    allowed: ["q", "p"],
  }
  // q separates only right, and p separates only left, so both questions are required.
  // Their only length-2 combination follows allowed order: q, then p.
  guard analyze(t, generous()) is Certified(MinimumLesson(lesson, lower)) else {
    fail("expected the two-question lesson")
  }
  assert_true(lesson == [("q", "1"), ("p", "1")])
  // Empty subset, then {q}, then {p}. left survives the first two; right survives {p}.
  assert_true(lower == ["left", "right"])
}

///|
test "a wide lesson stops before allocating an impossible witness list" {
  let qs = Array::makei(16, i => "q\{i}")
  let target = Array::make(16, "yes")
  let labels : Array[Array[String]] = [target]
  let rules : Array[String] = ["t"]
  for bit in 0..<16 {
    rules.push("r\{bit}")
    labels.push(Array::makei(16, i => if i == bit { "no" } else { "yes" }))
  }
  let t : @v.Task = {
    rules,
    questions: qs,
    allowed: qs,
    target: "t",
    labels,
  }
  assert_true(
    analyze(
      t,
      { max_steps: 100000, max_items: 1000, max_combinations: 1000 },
    )
    is Inconclusive,
  )
}
