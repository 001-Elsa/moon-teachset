///|
fn show(task : @v.Task, cert : @v.Certificate, limits : @v.Limits) -> Unit {
  match @v.verify(task, cert, limits) {
    ValidMinimum(k) => println("核验通过：最少需要 \{k} 道题")
    ValidRival(r) =>
      println("核验通过：当前题库不能区分目标与 \{r}")
    Invalid(msg) => println("证明被拒绝：\{msg}")
    Inconclusive => println("预算不足：未作数学判断")
  }
}

///|
fn main {
  let task : @v.Task = {
    rules: ["XOR", "OR", "AND", "LEFT", "ZERO"],
    questions: ["00", "01", "10", "11"],
    labels: [
      ["灭", "亮", "亮", "灭"],
      ["灭", "亮", "亮", "亮"],
      ["灭", "灭", "灭", "亮"],
      ["灭", "灭", "亮", "亮"],
      ["灭", "灭", "灭", "灭"],
    ],
    target: "XOR",
    allowed: ["00", "01", "10", "11"],
  }
  let limits : @v.Limits = {
    max_steps: 1000000,
    max_combinations: 10000,
    max_items: 10000,
  }
  println("① 自动出证，再用独立验证器复核")
  match @a.analyze(task, limits) {
    Certified(MinimumLesson(lesson, rivals) as cert) => {
      show(task, cert, limits)
      for entry in lesson {
        println("  选题 \{entry.0} → \{entry.1}")
        for col, question in task.questions {
          if question == entry.0 {
            for i, id in task.rules {
              if task.labels[i][col] != entry.1 {
                println(
                  "    排除 \{id}（它预测 \{task.labels[i][col]}）",
                )
              }
            }
          }
        }
      }
      for i, r in rivals {
        println("  只给 \{task.allowed[i]} 时，\{r} 仍符合标注")
      }
    }
    _ => abort("应当生成 XOR 最小性证明")
  }
  println("  手写教材 01、11 也不需要信任求解器：")
  show(
    task,
    MinimumLesson([("01", "亮"), ("11", "灭")], ["OR", "OR", "LEFT", "ZERO"]),
    limits,
  )
  let restricted : @v.Task = { ..task, allowed: ["00", "01", "10"], }
  println("② 禁用 11 后重新分析")
  match @a.analyze(restricted, limits) {
    Certified(IndistinguishableRival(_) as cert) =>
      show(restricted, cert, limits)
    _ => abort("应当生成不可区分见证")
  }
  println("③ 手写证明故意漏掉 10 的反证")
  show(
    task,
    MinimumLesson([("01", "亮"), ("11", "灭")], ["OR", "OR", "ZERO"]),
    limits,
  )
  println("④ 换成另一份最优教材 10、11")
  show(
    task,
    MinimumLesson([("10", "亮"), ("11", "灭")], ["OR", "OR", "LEFT", "ZERO"]),
    limits,
  )
}
