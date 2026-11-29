///|
fn xor_table() -> Task {
  {
    rules: ["xor", "or", "and", "left", "zero"],
    questions: ["00", "01", "10", "11"],
    allowed: ["00", "01", "10", "11"],
    target: "xor",
    labels: [
      ["0", "1", "1", "0"],
      ["0", "1", "1", "1"],
      ["0", "0", "0", "1"],
      ["0", "0", "1", "1"],
      ["0", "0", "0", "0"],
    ],
  }
}

///|
fn lim() -> Limits {
  { max_steps: 1000, max_items: 100, max_combinations: 100, }
}

///|
fn rejects(t : Task, c : Certificate) -> Bool {
  verify(t, c, lim()) is Invalid(_)
}

///|
test "both optimal XOR lessons accepted; sufficiency does not establish optimality" {
  let t = xor_table()
  let w = ["or", "or", "left", "zero"]
  for id in ["01", "10"] {
    assert_true(
      verify(t, MinimumLesson([(id, "1"), ("11", "0")], w), lim()) ==
      ValidMinimum(2),
    )
  }
  assert_true(
    rejects(
      t,
      MinimumLesson([("01", "1"), ("10", "1"), ("11", "0")], [
        "or", "or", "or", "or", "or", "or",
      ]),
    ),
  )
  assert_true(rejects(t, MinimumLesson([("01", "1")], ["or"])))
}

///|
test "witness ordering, omission, addition and tampering" {
  let t = xor_table()
  let a = [("01", "1"), ("11", "0")]
  for
    bad in [
      ["or", "or", "left"],
      ["or", "or", "left", "zero", "or"],
      ["or", "or", "left", "xor"],
      ["or", "or", "left", "?"],
      ["or", "or", "left", "or"],
    ] {
    assert_true(rejects(t, MinimumLesson(a, bad)))
  }
  let permuted = { ..t, allowed: ["11", "00", "10", "01"], }
  assert_true(rejects(permuted, MinimumLesson(a, ["or", "or", "left", "zero"])))
  assert_true(
    verify(permuted, MinimumLesson(a, ["zero", "or", "left", "or"]), lim()) ==
    ValidMinimum(2),
  )
}

///|
test "lesson labels, duplicates, forbidden questions" {
  let t = xor_table()
  let w = ["or", "or", "left", "zero"]
  for
    bad in [
      [("11", "1"), ("01", "1")],
      [("absent", "0"), ("01", "1")],
      [("11", "0"), ("11", "0")],
    ] {
    assert_true(rejects(t, MinimumLesson(bad, w)))
  }
  assert_true(
    rejects(
      { ..t, allowed: ["00", "01", "10"], },
      MinimumLesson([("11", "0"), ("01", "1")], w),
    ),
  )
}

///|
test "rival only valid on its allowed pool" {
  let t = xor_table()
  let small = { ..t, allowed: ["00", "01", "10"], }
  assert_true(
    verify(small, IndistinguishableRival("or"), lim()) == ValidRival("or"),
  )
  for id in ["or", "xor", "??"] {
    assert_true(rejects(t, IndistinguishableRival(id)))
  }
  assert_true(
    verify({ ..t, allowed: [], }, IndistinguishableRival("left"), lim()) ==
    ValidRival("left"),
  )
}

///|
test "empty and unit lessons; labels are opaque" {
  let t : Task = {
    rules: ["a"],
    questions: [],
    allowed: [],
    labels: [[]],
    target: "a",
  }
  assert_true(verify(t, MinimumLesson([], []), lim()) == ValidMinimum(0))
  assert_true(rejects(t, MinimumLesson([], ["a"])))
  let duo : Task = {
    rules: ["b", "a"],
    questions: ["q"],
    allowed: ["q"],
    target: "a",
    labels: [["blue"], ["紫色"]],
  }
  assert_true(
    verify(duo, MinimumLesson([("q", "紫色")], ["b"]), lim()) ==
    ValidMinimum(1),
  )
  assert_true(rejects(duo, MinimumLesson([("q", "紫色")], [])))
  assert_true(rejects(duo, MinimumLesson([], [])))
}

///|
test "validation distinguishes malformed from over budget" {
  let t = xor_table()
  for
    bad in [
      { ..t, rules: ["xor", "or", "and", "left", "or"], },
      { ..t, questions: ["00", "01", "01", "11"], },
      { ..t, allowed: ["00", "00"], },
      { ..t, allowed: ["bad"], },
      { ..t, labels: [], },
      { ..t, labels: [[], [], [], [], []], },
      { ..t, target: "unknown", },
    ] {
    assert_true(validate_task(bad, lim()) is TaskInvalid(_))
  }
  assert_true(validate_task(t, { ..lim(), max_items: 19, }) == TaskInconclusive)
  assert_true(validate_task(t, { ..lim(), max_steps: 13, }) == TaskInconclusive)
  assert_true(
    validate_task(t, { ..lim(), max_items: 20, max_steps: 14, }) == TaskValid,
  )
  assert_true(validate_task(t, { ..lim(), max_steps: -1, }) is TaskInvalid(_))
}

///|
test "shared step budget, exact witness cap and bounded certificate arrays" {
  let t = xor_table()
  let cert = MinimumLesson([("11", "0"), ("01", "1")], [
    "or", "or", "left", "zero",
  ])
  assert_true(
    verify(t, cert, { ..lim(), max_combinations: 3, }) == Inconclusive,
  )
  assert_true(
    verify(t, cert, { ..lim(), max_combinations: 4, }) == ValidMinimum(2),
  )
  assert_true(verify(t, cert, { ..lim(), max_steps: 14, }) == Inconclusive)
  assert_true(
    verify(t, MinimumLesson([], Array::make(21, "r")), {
      ..lim(),
      max_items: 20,
    }) ==
    Inconclusive,
  )
}

///|
test "lexicographic iterator incl empty and full widths" {
  let p = [0, 1]
  let order = [p.copy()]
  while next_combination(p, 4) {
    order.push(p.copy())
  }
  assert_true(order == [[0, 1], [0, 2], [0, 3], [1, 2], [1, 3], [2, 3]])
  assert_true(p == [2, 3])
  assert_false(next_combination([], 3))
  assert_false(next_combination([0, 1], 2))
}
