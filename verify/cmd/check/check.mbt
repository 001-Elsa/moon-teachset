///|
priv suberror WireError {
  Bad(String)
  Limit(String)
}

///|
#external
priv type FileResult

///|
extern "js" fn arg_count() -> Int32 =
  #| () => process.argv.length - 2

///|
/// Open the same descriptor we stat and read. Allocate at most the stat size + 1,
/// so a file growing between fstat and read cannot defeat the byte cap.
extern "js" fn read_arg(index : Int32) -> FileResult =
  #| i => {
  #|   const fs = typeof require === 'function' ? require('node:fs') : process.getBuiltinModule('node:fs');
  #|   let fd;
  #|   try {
  #|     fd = fs.openSync(process.argv[2+i], fs.constants.O_RDONLY | fs.constants.O_NONBLOCK);
  #|     const st = fs.fstatSync(fd);
  #|     if (!st.isFile()) return [1,'expected a regular file'];
  #|     if (st.size > 1048576) return [2,'file exceeds 1 MiB'];
  #|     const buf = Buffer.alloc(st.size + 1);
  #|     let n=0;
  #|     while(n<buf.length) {const got=fs.readSync(fd,buf,n,buf.length-n,null); if(got===0) break; n+=got;}
  #|     if(n>1048576) return [2,'file exceeds 1 MiB'];
  #|     if(n!==st.size) return [1,'file changed while reading'];
  #|     return [0,new TextDecoder('utf-8',{fatal:true,ignoreBOM:true}).decode(buf.subarray(0,n))];
  #|   } catch(e) {return [1,'file read or UTF-8 error: '+(e.code || e.name)];}
  #|   finally {if(fd!==undefined) fs.closeSync(fd);}
  #| }

///|
extern "js" fn FileResult::code(self : FileResult) -> Int32 =
  #| x => x[0]

///|
extern "js" fn FileResult::text(self : FileResult) -> String =
  #| x => x[1]

///|
extern "js" fn set_exit_code(code : Int32) -> Unit =
  #| n => {process.exitCode=n}

///|
fn document(index : Int32, name : String) -> Json raise WireError {
  let f = read_arg(index)
  match f.code() {
    0 =>
      @json.parse(f.text()[:], max_nesting_depth=32, reject_duplicate_keys=true) catch {
        DepthLimitExceeded => raise Limit("\{name}: nesting limit")
        e => raise Bad("\{name}: \{e}")
      }
    2 => raise Limit("\{name}: \{f.text()}")
    _ => raise Bad("\{name}: \{f.text()}")
  }
}

///|
fn fields(
  j : Json,
  keys : Array[String],
  context : String,
) -> Map[String, Json] raise WireError {
  guard j is Object(obj) else { raise Bad("\{context}: expected object") }
  for k in keys {
    if !obj.contains(k) {
      raise Bad("\{context}: missing \{k}")
    }
  }
  if obj.length() != keys.length() {
    raise Bad("\{context}: unknown field")
  }
  obj
}

///|
fn string_value(j : Json, ctx : String) -> String raise WireError {
  guard j is String(s) else { raise Bad("\{ctx}: expected string") }
  s
}

///|
fn array_value(j : Json, ctx : String) -> Array[Json] raise WireError {
  guard j is Array(a) else { raise Bad("\{ctx}: expected array") }
  if a.length() > 65536 {
    raise Limit("\{ctx}: array size limit")
  }
  a
}

///|
fn strings(j : Json, ctx : String) -> Array[String] raise WireError {
  let out = []
  for v in array_value(j, ctx) {
    out.push(string_value(v, ctx))
  }
  out
}

///|
fn task(j : Json) -> @v.Task raise WireError {
  let o = fields(
    j,
    ["format", "rules", "questions", "labels", "target", "allowed"],
    "task",
  )
  if string_value(o["format"], "format") != "teach-task/1" {
    raise Bad("unsupported task format")
  }
  let labels = []
  let mut cells = 0
  for row in array_value(o["labels"], "labels") {
    let arr = array_value(row, "label row")
    if arr.length() > 65536 - cells {
      raise Limit("table cell limit")
    }
    cells += arr.length()
    labels.push(strings(row, "label row"))
  }
  {
    rules: strings(o["rules"], "rules"),
    questions: strings(o["questions"], "questions"),
    labels,
    target: string_value(o["target"], "target"),
    allowed: strings(o["allowed"], "allowed"),
  }
}

///|
fn tuple_name(positions : Array[Int32], t : @v.Task) -> String {
  Json::array(positions.map(fn(p) { Json::string(t.allowed[p]) })).stringify()
}

///|
fn certificate(j : Json, t : @v.Task) -> @v.Certificate raise WireError {
  guard j is Object(obj) else { raise Bad("certificate: expected object") }
  guard obj.get("kind") is Some(String(kind)) else {
    raise Bad("certificate: missing or invalid kind")
  }
  let keys = match kind {
    "minimum" => ["format", "kind", "lesson", "lower"]
    "indistinguishable" => ["format", "kind", "rival"]
    _ => raise Bad("unknown certificate kind")
  }
  let o = fields(j, keys, "certificate")
  if string_value(o["format"], "format") != "teach-cert/1" {
    raise Bad("unsupported certificate format")
  }
  if kind == "indistinguishable" {
    return IndistinguishableRival(string_value(o["rival"], "rival"))
  }
  let lesson = []
  for item in array_value(o["lesson"], "lesson") {
    let a = array_value(item, "lesson entry")
    if a.length() != 2 {
      raise Bad("lesson entry must be [qid,label]")
    }
    lesson.push(
      (string_value(a[0], "question id"), string_value(a[1], "target label")),
    )
  }
  let lower = array_value(o["lower"], "lower")
  if lower.length() > 16384 {
    raise Limit("lower combination limit")
  }
  let k = lesson.length()
  let n = t.allowed.length()
  if k > n {
    raise Bad("more lesson entries than allowed questions")
  }
  let rivals = []
  let width = if k > 0 { k - 1 } else { 0 }
  let positions = Array::makei(width, i => i)
  let mut more = k > 0
  for i, row in lower {
    if !more {
      raise Bad("extra lower tuple \{i}")
    }
    let w = fields(row, ["questions", "rival"], "lower row")
    let qs = array_value(w["questions"], "lower questions")
    if qs.length() != width {
      raise Bad(
        "wrong width in lower tuple \{i}; expected \{tuple_name(positions,t)}",
      )
    }
    for p, col in positions {
      if string_value(qs[p], "lower question") != t.allowed[col] {
        raise Bad(
          "lower tuple \{i} does not match allowed-position order; expected \{tuple_name(positions,t)}",
        )
      }
    }
    rivals.push(string_value(w["rival"], "lower rival"))
    // Advance from the expected positions, never from the certificate's IDs.
    more = @v.next_combination(positions, n)
  }
  if more {
    raise Bad(
      "missing lower tuple after \{lower.length()} rows; expected \{tuple_name(positions,t)}",
    )
  }
  MinimumLesson(lesson, rivals)
}

///|
fn check() -> Json raise WireError {
  if arg_count() != 2 {
    raise Bad("usage: node check.js TASK.json CERT.json")
  }
  let t = task(document(0, "task"))
  let limits : @v.Limits = {
    max_items: 65536,
    max_combinations: 16384,
    max_steps: 2000000,
  }
  match @v.validate_task(t, limits) {
    TaskValid => ()
    TaskInvalid(s) => raise Bad(s)
    TaskInconclusive => raise Limit("task budget exceeded")
  }
  let c = certificate(document(1, "certificate"), t)
  match @v.verify(t, c, limits) {
    Invalid(s) => raise Bad(s)
    Inconclusive => raise Limit("verification budget exceeded")
    ValidMinimum(k) =>
      {
        "status": "valid",
        "kind": "minimum",
        "size": Json::number(k.to_double()),
      }
    ValidRival(id) => {
      let by_q : Map[String, Int32] = Map([])
      for i, q in t.questions {
        by_q[q] = i
      }
      let by_r : Map[String, Int32] = Map([])
      for i, r in t.rules {
        by_r[r] = i
      }
      let target = t.labels[by_r[t.target]]
      let rival = t.labels[by_r[id]]
      let columns : Array[Json] = []
      for q in t.allowed {
        let col = by_q[q]
        columns.push({
          "question": Json::string(q),
          "target_label": Json::string(target[col]),
          "rival_label": Json::string(rival[col]),
        })
      }
      {
        "status": "valid",
        "kind": "indistinguishable",
        "rival": Json::string(id),
        "columns": Json::array(columns),
      }
    }
  }
}

///|
fn main {
  let response : Json = check() catch {
    Bad(s) => {
      set_exit_code(1)
      { "status": "invalid", "reason": Json::string(s) }
    }
    Limit(s) => {
      set_exit_code(2)
      { "status": "inconclusive", "reason": Json::string(s) }
    }
  }
  println(response.stringify())
}
