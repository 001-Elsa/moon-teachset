///|
/// Output is a mathematical claim only if the independent verifier accepted it.
#derive(Debug, Eq)
pub(all) enum Analysis {
  Certified(@v.Certificate)
  Inconclusive
  InvalidInput(String)
}

///|
pub extend Analysis with Eq::{equal, not_equal}

///|
pub extend Analysis with @debug.Debug::{to_repr}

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
/// A produced certificate is accepted only against the original table.
fn finish(
  t : @v.Task,
  l : @v.Limits,
  b : Budget,
  c : @v.Certificate,
) -> Analysis {
  match @v.verify(t, c, { ..l, max_steps: b.left }) {
    ValidMinimum(_) | ValidRival(_) => Certified(c)
    Invalid(_) | Inconclusive => Inconclusive
  }
}

///|
/// One closed call. The whole prediction table is already present; nothing is queried,
/// hypothesized, or revised. The result is either one minimum labeled lesson or one
/// rival that matches the target on every allowed question.
pub fn analyze(task : @v.Task, limits : @v.Limits) -> Analysis {
  match @v.validate_task(task, limits) {
    TaskInvalid(msg) => InvalidInput(msg)
    TaskInconclusive => Inconclusive
    TaskValid => run(task, limits) catch { Stop => Inconclusive }
  }
}

///|
priv struct Sheet {
  task : @v.Task
  cols : Array[Int32]
  rivals : Array[Int32]
  truth : Array[String]
}

///|
fn sheet(t : @v.Task, b : Budget) -> Sheet raise Unfinished {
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
  { task: t, cols, rivals, truth: t.labels[target] }
}

///|
/// Whether this exact allowed-index selection makes every rival disagree somewhere.
fn separates(s : Sheet, b : Budget, pick : Array[Int32]) -> Bool raise Unfinished {
  for r in s.rivals {
    b.take(1)
    let mut separated = false
    for j in pick {
      b.take(1)
      if s.task.labels[r][s.cols[j]] != s.truth[s.cols[j]] {
        separated = true
        break
      }
    }
    if !separated {
      return false
    }
  }
  true
}

///|
/// Walk allowed-index combinations of one fixed width, in lexicographic order.
fn first_of_width(
  s : Sheet,
  b : Budget,
  width : Int32,
) -> Array[Int32]? raise Unfinished {
  let n = s.cols.length()
  if width == 0 {
    b.take(1)
    return if separates(s, b, []) { Some([]) } else { None }
  }
  b.take(width)
  let pick = Array::makei(width, i => i)
  while true {
    b.take(1)
    if separates(s, b, pick) {
      let hit = Array::make(width, 0)
      for i, j in pick {
        hit[i] = j
      }
      return Some(hit)
    }
    b.take(width)
    if !@v.next_combination(pick, n) {
      break
    }
  }
  None
}

///|
fn run(t : @v.Task, l : @v.Limits) -> Analysis raise Unfinished {
  let b : Budget = { left: l.max_steps }
  // validate_task on TaskValid consumed exactly these steps. Charge them again
  // so the remaining budget matches the verifier's accounting.
  b.take(1)
  b.take(t.rules.length())
  b.take(t.questions.length())
  b.take(t.allowed.length())
  if t.rules.length() == 1 {
    return finish(t, l, b, @v.MinimumLesson([], []))
  }
  let s = sheet(t, b)
  let n = s.cols.length()
  b.take(n)
  for r in s.rivals {
    b.take(1)
    let mut differs = false
    for col in s.cols {
      b.take(1)
      if t.labels[r][col] != s.truth[col] {
        differs = true
        break
      }
    }
    if !differs {
      return finish(t, l, b, @v.IndistinguishableRival(t.rules[r]))
    }
  }
  // Shortest first. Failure of every smaller width is why the hit is minimum.
  let mut chosen : Array[Int32] = []
  let mut found = false
  for width in 1..=n {
    b.take(1)
    match first_of_width(s, b, width) {
      Some(pick) => {
        chosen = pick
        found = true
        break
      }
      None => ()
    }
  }
  if !found {
    raise Stop
  }
  let k = chosen.length()
  let lesson : Array[(String, String)] = []
  for j in chosen {
    b.take(1)
    let col = s.cols[j]
    lesson.push((t.allowed[j], s.truth[col]))
  }
  // Number of (k-1)-subsets, using the smaller binomial arm. Stop before
  // allocating a witness list that cannot fit the remaining budget.
  let arm = k - 1
  let span = if arm < n - arm { arm } else { n - arm }
  let cap = l.max_combinations.min(l.max_items).min(b.left)
  if k > 1 && cap < 1 {
    raise Stop
  }
  let mut count = 1L
  for i in 0..<span {
    b.take(1)
    count = count * (n - i).to_int64() / (i + 1).to_int64()
    if count > cap.to_int64() {
      raise Stop
    }
  }
  let lower : Array[String] = []
  if arm > 0 {
    b.take(arm)
  }
  let tuple = Array::makei(arm, i => i)
  while true {
    if lower.length() >= l.max_combinations || lower.length() >= l.max_items {
      raise Stop
    }
    b.take(1)
    let mut hit : Int32? = None
    for r in s.rivals {
      b.take(1)
      let mut agrees = true
      for j in tuple {
        b.take(1)
        if t.labels[r][s.cols[j]] != s.truth[s.cols[j]] {
          agrees = false
          break
        }
      }
      if agrees {
        hit = Some(r)
        break
      }
    }
    match hit {
      None => raise Stop
      Some(r) => lower.push(t.rules[r])
    }
    if arm == 0 {
      break
    }
    b.take(arm)
    if !@v.next_combination(tuple, n) {
      break
    }
  }
  finish(t, l, b, @v.MinimumLesson(lesson, lower))
}
