///|
/// Independent truth oracle: all subsets, no analyzer search, no certificate helper.
fn brute(task : @v.Task, target : Int32, allowed_mask : Int32) -> Int32? {
  let mut best = 9
  for mask in 0..<8 {
    if (mask & allowed_mask) != mask {
      continue
    }
    let mut size = 0
    for q in 0..<3 {
      if (mask & (1 << q)) != 0 {
        size += 1
      }
    }
    let mut unique = true
    for r in 0..<3 {
      if r == target {
        continue
      }
      let mut different = false
      for q in 0..<3 {
        if (mask & (1 << q)) != 0 && task.labels[target][q] != task.labels[r][q] {
          different = true
        }
      }
      if !different {
        unique = false
      }
    }
    if unique && size < best {
      best = size
    }
  }
  if best == 9 {
    None
  } else {
    Some(best)
  }
}

///|
test "independent oracle: all three-question binary rival pairs, targets and allowed pools" {
  let names = ["A", "B", "C"]
  let qs = ["x", "y", "z"]
  let limits : @v.Limits = {
    max_steps: 1000000,
    max_items: 1000,
    max_combinations: 1000,
  }
  let mut count = 0
  // The first rule can be fixed to 000: flipping an entire binary column preserves all disagreements.
  for b in 0..<8 {
    for c in 0..<8 {
      let labels = [0, b, c].map(fn(n) {
        [0, 1, 2].map(fn(q) { if (n & (1 << q)) == 0 { "off" } else { "on" } })
      })
      for target in 0..<3 {
        for pool in 0..<8 {
          let allowed : Array[String] = []
          for q in 0..<3 {
            if (pool & (1 << q)) != 0 {
              allowed.push(qs[q])
            }
          }
          let task : @v.Task = {
            rules: names,
            questions: qs,
            labels,
            target: names[target],
            allowed,
          }
          let expect = brute(task, target, pool)
          match @a.analyze(task, limits) {
            Certified(cert) =>
              match (@v.verify(task, cert, limits), expect) {
                (ValidMinimum(k), Some(want)) => assert_eq(k, want)
                (ValidRival(_), None) => ()
                _ =>
                  fail(
                    "结论与全子集枚举不符：\{b}/\{c}/\{target}/\{pool}",
                  )
              }
            _ =>
              fail(
                "充足预算的小表不应未决：\{b}/\{c}/\{target}/\{pool}",
              )
          }
          count += 1
        }
      }
    }
  }
  assert_eq(count, 1536)
}
