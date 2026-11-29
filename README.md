# moon-teachset · 有限规则机器教学证书库

给定一张完整的预测表、一个目标规则和一份允许使用的题单，本库回答：**多少道有正确标签的题，足以且恰好足以把目标与所有竞争规则区分开？** 若没有任何选题方案，返回一个在全部允许题上都与目标一致的具体竞争规则。所有结论都针对这张表，不是对真实学习者、神经网络或未列入的规则的保证。

## 第三方验收（不安装 MoonBit 或求解器）

拿到原始任务 JSON（含目标和允许题目）以及外部程序生成的证书 JSON 后，使用独立发布的验证器运行 `node handoff/check.cjs handoff/xor.task.json handoff/xor.cert.json`。验证器不调用出题程序，不信任它声称的最短长度。完整文件格式、错误退出码及如何在干净目录复现见[第三方验收说明](handoff/README.md)。

## 本机快速开始

在项目根目录运行（本机 MoonBit 安装在 `~/.moon/bin`）：

```sh
export PATH="$HOME/.moon/bin:$PATH"
moon test verify analyze acceptance
moon run acceptance/demo
```

本机工具链的默认测试目标为 Wasm。本机也已验证 Native；若系统默认选到与链接器不兼容的 macOS 27 SDK，可单次指定 `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX15.4.sdk moon test --target native verify analyze acceptance`，不必更改系统配置。

不需要账号、API key、求解器或联网训练。`verify/` 本身是独立的 **零第三方依赖模块**：只要校验证书，不必带上 `analyze/` 或工作区。可将 `verify/` 单独复制出去运行 `moon test`。

| 位置 | 用途 |
|---|---|
| [verify](verify/) | `001-Elsa/teachverify`：原始任务、证书、结构校验和独立证明检查。只需要验证时选它。 |
| [analyze](analyze/) | `001-Elsa/teachset`：一次接收完整预测表，按允许题组合从短到长查找最小教材，或指出不可区分的竞争规则，最后调用独立验证器。 |
| [可运行演示](acceptance/demo/main.mbt) | 四次实际调用：求解 XOR、禁题后再算、拒绝被删改的证明、接受另一份最优教材。 |
| [独立穷举测试](acceptance/oracle_test.mbt) | 不调用分析器的搜索过程或任何证明辅助函数；直接枚举所有子集作为对照。 |
| [功能重叠说明](NOVELTY.md) | 已有项目、实际复用的能力、快照边界。 |

Mooncakes 模块名为 `001-Elsa/teachverify` 与 `001-Elsa/teachset`，`teachverify` 为 `0.1.0`，`teachset` 为 `0.2.0`。
本项目自有代码采用 MIT 许可证，没有第三方求解器源码。

## 作为外部调用者

在工作区里可导入 `"001-Elsa/teachverify" @v`，需要出证时再导入 `"001-Elsa/teachset" @a`。输入和公共数据都使用普通 MoonBit 类型：

```moonbit
let task : @v.Task = {
  rules: ["XOR", "OR", "AND", "LEFT", "ZERO"],
  questions: ["00", "01", "10", "11"],
  labels: [["0","1","1","0"], ["0","1","1","1"],
           ["0","0","0","1"], ["0","0","1","1"], ["0","0","0","0"]],
  target: "XOR", allowed: ["00","01","10","11"],
}
let limits : @v.Limits = { max_steps: 1000000, max_combinations: 10000, max_items: 10000 }
let result = @a.analyze(task, limits)
// 可以完全绕过出证器，核验别人手写的一份证明：
let checked = @v.verify(task, MinimumLesson(
  [("01","1"), ("11","0")], ["OR","OR","LEFT","ZERO"],
), limits)
```

- 标签是字符串，支持任意离散类别；空字符串也可以是一个真实类别，**不能用它暗指缺失值**。缺列、缺行、重复 ID、未声明的目标或允许题等属于输入错误。不同 ID、相同预测是合法输入，可能是“教不会”的原因。
- `analyze` 的结果是 `Certified(certificate)`、`Inconclusive` 或 `InvalidInput(reason)`。`verify` 对应返回 `ValidMinimum(k)`、`ValidRival(id)`、`Invalid(reason)` 或 `Inconclusive`。`Invalid` 否定的是**这份证明或输入**，不是自动证明问题无解。
- 一次调用只接收完整预测表。返回 `Certified(MinimumLesson(...))` 或 `Certified(IndistinguishableRival(...))`；输入错误是 `InvalidInput`，预算不够是 `Inconclusive`。没有“下一题”、候选提交或外部优化器接口。

## 怎么证明

**最小教材。** `MinimumLesson(lesson, witnesses)` 里，`lesson` 是题 ID 与正确标签的二元组。验证器从原表检查每条竞争规则至少在一道入选题上与目标不同。这给出上界 `k = lesson.length()`。对下界，它**自己**枚举允许题的每个 `k-1` 元子集，逐项核实对应的竞争规则在该子集上完全同意目标。所有比 `k-1` 更短的教材都能扩展成 `k-1` 题；如果扩展后都无法教会，原教材也不可能教会。因此上下界相等。

**见证的规范顺序。** 不按字符串排序，而是按 `allowed` **位置**的递增组合字典序。例如允许题顺序是 `[C,A,D,B]`，若每个子集有两题，见证依次对应 `CA, CD, CB, AD, AB, DB`。同一竞争规则可反复作为见证。教材本身也按这个位置顺序，长度相同的候选取第一次找到的那组。`k=1` 时恰有一个空子集，需要一个竞争规则 ID；`k=0` 时必须没有竞争规则、没有下界见证。

**不可区分。** `IndistinguishableRival(id)` 必须引用目标之外的一行，且它在每一道允许题上的标签都等于目标。空题库里只要有竞争者，就无法区分；只有目标这一行时最小教材为空。

**XOR 的两项结论。** 教材 `01→1, 11→0` 有效；`00,01,10,11` 各自的单题幸存者可以是 `OR,OR,LEFT,ZERO`。因此 1 题一定不够。删掉允许题 `11` 后，`OR` 与 `XOR` 在 `00,01,10` 上完全相同。除了这个示例，测试还覆盖预算、篡改标签、相同长度的选择顺序和非二元标签。改变表、目标或允许题时必须重新验证；旧证书若仍成立可以通过，不按版本号假设它有效或失效。

## 规模边界

本版本为可审计的小型有限表设计。`max_combinations` 限制下界组合数；`max_items` 是结构条目数上限，不是字节数；`max_steps` 是逻辑工作预算，不是毫秒、CPU 指令数或进程内存上限。上限不能把近似解变成最优证据。证书可能含有 `C(允许题数,k-1)` 个见证，即便候选教材很短，也可能无法在预算内证明。外部传入的字符串/数组已经分配，处理不受信任的文件时应在解码前另设文件大小限制。文件工具支持显式版本的 `teach-task/1`、`teach-cert/1`；不提供密码学签名、数据来源认证、网络服务或学习器训练。核验的真值始终相对于验证方提供的原表。
