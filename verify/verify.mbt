///|
/// A closed, deterministic prediction table. Rows follow rules; columns follow questions.
#derive(Debug, Eq)
pub(all) struct Task {
  rules : Array[String]
  questions : Array[String]
  labels : Array[Array[String]]
  target : String
  allowed : Array[String]
}

///|
/// Nonnegative resource limits. max_items bounds each input array and total label cells.
/// max_steps counts structural operations (not wall-clock time or UTF-8 bytes).
#derive(Debug, Eq)
pub(all) struct Limits {
  max_steps : Int32
  max_combinations : Int32
  max_items : Int32
}

///|
/// For a lesson of length k > 0, witnesses follow increasing lexicographic
/// (k-1)-tuples of *positions* in Task::allowed, not sorted question IDs.
#derive(Debug, Eq)
pub(all) enum Certificate {
  MinimumLesson(Array[(String, String)], Array[String])
  IndistinguishableRival(String)
}

///|
#derive(Debug, Eq)
pub(all) enum Verdict {
  ValidMinimum(Int32)
  ValidRival(String)
  Invalid(String)
  Inconclusive
}

///|
priv suberror Stop {
  Bad(String)
  Exhausted
}

///|
priv struct Fuel {
  mut left : Int32
}

///|
fn Fuel::spend(self : Fuel, n : Int32) -> Unit raise Stop {
  if n > self.left {
    raise Exhausted
  }
  self.left -= n
}

///|
priv struct Table {
  rows : Map[String, Int32]
  allowed : Map[String, Int32]
  cols : Array[Int32]
  target : Int32
}

///|
fn prepare(t : Task, l : Limits, fuel : Fuel) -> Table raise Stop {
  if l.max_steps < 0 || l.max_combinations < 0 || l.max_items < 0 {
    raise Bad("Limits must be nonnegative")
  }
  fuel.spend(1)
  let n = t.rules.length()
  let m = t.questions.length()
  if n > l.max_items ||
    m > l.max_items ||
    t.allowed.length() > l.max_items ||
    t.labels.length() > l.max_items {
    raise Exhausted
  }
  if n == 0 {
    raise Bad("Missing target: rules is empty")
  }
  if n != t.labels.length() {
    raise Bad("Number of label rows differs from number of rules")
  }
  // Check the cell bound by division before allocating anything proportional to n*m.
  if m > l.max_items / n {
    raise Exhausted
  }
  let rows : Map[String, Int32] = Map([])
  for i, id in t.rules {
    fuel.spend(1)
    if rows.get(id) is Some(_) {
      raise Bad("Duplicate rule ID at row \{i}")
    }
    rows[id] = i
    if t.labels[i].length() != m {
      raise Bad("Wrong label count at row \{i}")
    }
  }
  let target = match rows.get(t.target) {
    Some(i) => i
    None => raise Bad("Target is not a declared rule")
  }
  let columns : Map[String, Int32] = Map([])
  for i, id in t.questions {
    fuel.spend(1)
    if columns.get(id) is Some(_) {
      raise Bad("Duplicate question ID at column \{i}")
    }
    columns[id] = i
  }
  let allowed : Map[String, Int32] = Map([])
  let cols = []
  for i, id in t.allowed {
    fuel.spend(1)
    if allowed.get(id) is Some(_) {
      raise Bad("Duplicate allowed question at position \{i}")
    }
    let col = match columns.get(id) {
      Some(c) => c
      None => raise Bad("Unknown allowed question at position \{i}")
    }
    allowed[id] = col
    cols.push(col)
  }
  { rows, allowed, cols, target, }
}

///|
/// A well-formed table alone implies no teaching claim.
#derive(Debug, Eq)
pub(all) enum TaskStatus {
  TaskValid
  TaskInvalid(String)
  TaskInconclusive
}

///|
pub fn validate_task(task : Task, limits : Limits) -> TaskStatus {
  try {
    let _ = prepare(task, limits, { left: limits.max_steps, })
    TaskValid
  } catch {
    Bad(s) => TaskInvalid(s)
    Exhausted => TaskInconclusive
  }
}

///|
/// Advance a valid strictly increasing tuple of indices from 0..<n.
/// On exhaustion (including an empty tuple) returns false without mutation.
/// Precondition: 0 <= n and the input tuple is already a valid combination.
pub fn next_combination(indices : Array[Int32], n : Int32) -> Bool {
  let k = indices.length()
  if k == 0 || k > n {
    return false
  }
  for i = k - 1; i >= 0; i = i - 1 {
    if indices[i] < n - (k - i) {
      indices[i] += 1
      for j = i + 1; j < k; j = j + 1 {
        indices[j] = indices[j - 1] + 1
      }
      return true
    }
  }
  false
}

///|
fn rival(tab : Table, id : String, context : String) -> Int32 raise Stop {
  match tab.rows.get(id) {
    None => raise Bad("\{context}: unknown rival rule")
    Some(i) if i == tab.target =>
      raise Bad("\{context}: target cannot be its own rival")
    Some(i) => i
  }
}

///|
fn check_cert(t : Task, c : Certificate, lim : Limits) -> Verdict raise Stop {
  let fuel : Fuel = { left: lim.max_steps, }
  let tab = prepare(t, lim, fuel)
  let truth = t.labels[tab.target]
  match c {
    IndistinguishableRival(id) => {
      fuel.spend(1)
      let row = t.labels[rival(tab, id, "Indistinguishability witness")]
      for pos, col in tab.cols {
        fuel.spend(1)
        if row[col] != truth[col] {
          raise Bad("Rival differs from target at allowed position \{pos}")
        }
      }
      ValidRival(id)
    }
    MinimumLesson(lesson, witnesses) => {
      if lesson.length() > lim.max_items || witnesses.length() > lim.max_items {
        raise Exhausted
      }
      let seen : Map[String, Bool] = Map([])
      let selected = []
      for i, entry in lesson {
        fuel.spend(1)
        let (id, label) = entry
        if seen.get(id) is Some(_) {
          raise Bad("Duplicate lesson question at position \{i}")
        }
        seen[id] = true
        let col = match tab.allowed.get(id) {
          None => raise Bad("Question at lesson position \{i} is not allowed")
          Some(idx) => idx
        }
        if label != truth[col] {
          raise Bad("Wrong target label at lesson position \{i}")
        }
        selected.push(col)
      }
      for ri, row in t.labels {
        fuel.spend(1)
        if ri != tab.target {
          let mut excluded = false
          for col in selected {
            fuel.spend(1)
            if row[col] != truth[col] {
              excluded = true
              break
            }
          }
          if !excluded {
            raise Bad("Lesson does not exclude rival at row \{ri}")
          }
        }
      }
      let k = selected.length()
      if k == 0 {
        if witnesses.length() != 0 {
          raise Bad("Empty lesson cannot have lower-bound witnesses")
        }
        return ValidMinimum(0)
      }
      let width = k - 1
      fuel.spend(width)
      let indices = Array::makei(width, i => i)
      let mut count = 0
      while true {
        if count >= lim.max_combinations {
          raise Exhausted
        }
        fuel.spend(1)
        if count >= witnesses.length() {
          raise Bad("Missing lower-bound witness at combination \{count}")
        }
        let ri = rival(tab, witnesses[count], "Lower-bound witness \{count}")
        for pos in indices {
          fuel.spend(1)
          let col = tab.cols[pos]
          if t.labels[ri][col] != truth[col] {
            raise Bad(
              "Witness \{count} differs from target at allowed position \{pos}",
            )
          }
        }
        count += 1 // count was strictly below max_combinations before incrementing.
        fuel.spend(width)
        if !next_combination(indices, tab.cols.length()) {
          break
        }
      }
      if count != witnesses.length() {
        raise Bad("Extra lower-bound witnesses: expected \{count}")
      }
      ValidMinimum(k)
    }
  }
}

///|
/// Verify the claim against the supplied task without trusting a solver.
pub fn verify(
  task : Task,
  certificate : Certificate,
  limits : Limits,
) -> Verdict {
  check_cert(task, certificate, limits) catch {
    Bad(s) => Invalid(s)
    Exhausted => Inconclusive
  }
}
