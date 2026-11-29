///|
/// Output is a mathematical claim only if the independent verifier accepted it.
#derive(Debug, Eq)
pub(all) enum Analysis {
  Certified(@v.Certificate)
  Inconclusive
  InvalidInput(String)
}

///|
/// External optimizers submit candidate indices in Task.allowed order, not a proof.
/// This data boundary deliberately accepts no uninterruptible callbacks.
#derive(Debug, Eq)
pub(all) enum Backend {
  Constraint
  Proposed(Array[Int32])
}

///|
pub extend Analysis with Eq::{equal, not_equal}

///|
pub extend Backend with Eq::{equal, not_equal}

///|
pub extend Analysis with @debug.Debug::{to_repr}

///|
pub extend Backend with @debug.Debug::{to_repr}

///|
priv suberror Unfinished {
  Stop
}

///|
priv struct Budget {
  mut left : Int32
}

///|
fn Budget::take(b : Budget, n : Int32) -> Unit raise Unfinished {
  if n < 0 || n > b.left {
    raise Stop
  }
  b.left -= n
}

///|
/// No optimized backend may issue a claim. Verify against original input, not a reduced cover matrix.
fn finish(
  t : @v.Task,
  l : @v.Limits,
  b : Budget,
  c : @v.Certificate,
) -> Analysis {
  match @v.verify(t, c, { ..l, max_steps: b.left, }) {
    ValidMinimum(_) | ValidRival(_) => Certified(c)
    Invalid(_) | Inconclusive => Inconclusive
  }
}

///|
pub fn analyze(task : @v.Task, limits : @v.Limits) -> Analysis {
  analyze_with(task, limits, Constraint)
}

///|
pub fn analyze_with(
  task : @v.Task,
  limits : @v.Limits,
  backend : Backend,
) -> Analysis {
  match @v.validate_task(task, limits) {
    TaskInvalid(msg) => InvalidInput(msg)
    TaskInconclusive => Inconclusive
    TaskValid => run(task, limits, backend) catch { Stop => Inconclusive }
  }
}

///|
fn run(
  t : @v.Task,
  l : @v.Limits,
  backend : Backend,
) -> Analysis raise Unfinished {
  let b : Budget = { left: l.max_steps, }
  // validate_task on TaskValid consumed exactly these steps. Charge separately to avoid overflow.
  b.take(1)
  b.take(t.rules.length())
  b.take(t.questions.length())
  b.take(t.allowed.length())
  if t.rules.length() == 1 {
    return finish(t, l, b, @v.MinimumLesson([], []))
  }
  let qmap : Map[String, Int32] = Map([])
  for i, q in t.questions {
    b.take(1)
    qmap[q] = i
  }
  let cols : Array[Int32] = []
  for q in t.allowed {
    b.take(1)
    cols.push(qmap[q])
  }
  let mut target = 0
  let rivals : Array[Int32] = []
  for i, id in t.rules {
    b.take(1)
    if id == t.target {
      target = i
    } else {
      rivals.push(i)
    }
  }
  let truth = t.labels[target]
  let n = cols.length()
  b.take(n)
  let cover : Array[Array[Int32]] = Array::makei(n, _ => [])
  for rid, r in rivals {
    b.take(1)
    let mut differs = false
    for j, col in cols {
      b.take(1)
      if t.labels[r][col] != truth[col] {
        differs = true
        cover[j].push(rid)
      }
    }
    if !differs {
      return finish(t, l, b, @v.IndistinguishableRival(t.rules[r]))
    }
  }
  let proposed = match backend {
    Proposed(ids) => ids
    Constraint => {
      if b.left == 0 {
        raise Stop
      }
      // Upstream enumerates candidate solutions. Cap working set even on generous caller budgets.
      if n > 64 || rivals.length() > 512 {
        raise Stop
      }
      b.take(n)
      let model = match
        @cp.set_covering(rivals.length(), cover, Array::make(n, 1)) {
        Some(m) => m
        None => raise Stop
      }
      if b.left == 0 {
        raise Stop
      }
      let node_cap = if b.left < 32768 { b.left } else { 32768 }
      model.solver.configure(@cp.default_search_config().node_budget(node_cap))
      let best = model.solve()
      let stats = model.stats()
      b.take(stats.node_count())
      if stats.is_truncated() {
        raise Stop
      }
      match best {
        Some(opt) => {
          b.take(n)
          model.selected_sets(opt.solution())
        }
        None => raise Stop
      }
    }
  }
  let k = proposed.length()
  // There is at least one rival here. Reject malformed backend data as an uncertified result.
  if k == 0 || k > n {
    raise Stop
  }
  let selected : Map[Int32, Bool] = Map([])
  for j in proposed {
    b.take(1)
    if j < 0 || j >= n || selected.contains(j) {
      raise Stop
    }
    selected[j] = true
  }
  let lesson : Array[(String, String)] = []
  for j, col in cols {
    b.take(1)
    if selected.contains(j) {
      lesson.push((t.allowed[j], truth[col]))
    }
  }
  // C(n,k-1), stop at first over-cap intermediate. Before multiplication acc is at
  // most Int.MAX_VALUE, so acc * n fits signed Int64. Use the smaller binomial arm.
  let r = k - 1
  let width = if r < n - r { r } else { n - r }
  let cap = l.max_combinations.min(l.max_items).min(b.left)
  if cap < 1 {
    raise Stop
  }
  let mut count = 1L
  for i in 0..<width {
    b.take(1)
    count = count * (n - i).to_int64() / (i + 1).to_int64()
    if count > cap.to_int64() {
      raise Stop
    }
  }
  let lower : Array[String] = []
  b.take(k - 1)
  let tuple = Array::makei(k - 1, i => i)
  while true {
    if lower.length() >= l.max_combinations || lower.length() >= l.max_items {
      raise Stop
    }
    b.take(1)
    let mut found = false
    for r in rivals {
      b.take(1)
      let mut agrees = true
      for j in tuple {
        b.take(1)
        if t.labels[r][cols[j]] != truth[cols[j]] {
          agrees = false
          break
        }
      }
      if agrees {
        lower.push(t.rules[r])
        found = true
        break
      }
    }
    // This (k-1)-tuple is already a teaching set: candidate was not minimum.
    if !found {
      raise Stop
    }
    b.take(tuple.length())
    if !@v.next_combination(tuple, n) {
      break
    }
  }
  finish(t, l, b, @v.MinimumLesson(lesson, lower))
}
