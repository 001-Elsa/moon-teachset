# 交给第三方验收

验证方持有自己的**原始表、目标 ID、允许题单**（三者放在同一任务 JSON 内），以及任意出题程序交付的证书 JSON。目标不能省略：不指定目标，就谈不上“哪些规则与它同答”。检查器和 Node.js 是验证方的工具，不是出题方提供的证明内容。无需安装 MoonBit、Python、求解器或 npm 包，也不用联网。若不信任随附的构建产物，可以用公开的验证器源代码自行构建。

在本目录运行以下三条命令：

```sh
node check.cjs xor.task.json xor.cert.json                # 退出 0，最小题数 2
node check.cjs xor.task.json missing.cert.json            # 退出 1，缺少 10 的下界证据
node check.cjs restricted.task.json restricted.cert.json  # 退出 0，逐列列出 XOR 和 OR 的同答
```

没有隐含数据库、训练集或调用方给的最优值。请使用自己信任的原表，**不要让提交者同时替换原表与证书**。核验保证结论对传入的表成立，不验证原表的来源，也不证明现实中所有可能的规则都已列入。

## 给其他语言的生产者

- [示例原表](xor.task.json) `format: "teach-task/1"`。`rules` 和 `questions` 定义矩阵的行、列顺序；`labels` 是完整字符串矩阵，`target` 是规则 ID，`allowed` 是允许题的有序子集。没有“训练标签”从证书覆盖原表的机制。
- [最小性证书](xor.cert.json) `format: "teach-cert/1"`、`kind: "minimum"`。`lesson` 每项是 `[题ID,目标标签]`；`lower` 每项为 `{ "questions": [题ID,…], "rival": "竞争规则ID" }`。对于 k 道教材，必须依次列出每个 k−1 题子集；按 `allowed` 中的**位置字典序**，不是按题 ID 排序。k=1 也必须提交空题集 `[]` 的一个竞争者；k=0 没有下界项。不能只证明“从这份教材中删一题就不够”。
- [不可区分证书](restricted.cert.json) 只有 `format`、`kind: "indistinguishable"` 和 `rival`。证书本身不用抄写两个规则的预测。检查器从原表读取它们，并在成功输出的 `columns` 中按 `allowed` 顺序给出每道题、目标预测和竞争者预测。把 `11` 加回允许题目后，用同一张证书将不再通过。
- 有效数学结论返回 `status: "valid"`、退出码 `0`；无效输入或不成立的证明返回 `status: "invalid"`、退出码 `1`；超过验证预算返回 `status: "inconclusive"`、退出码 `2`。调用方不能把未决解释成无解或成立。输入必须是 UTF-8 普通文件；两个文件分别限 1 MiB，拒绝重复 JSON 键、未知字段和未知格式版本；嵌套最多 32 层。文件工具的原表标签最多 65,536 格，下界最多 16,384 项，核心验证预算为 2,000,000 个结构步骤。

## 怎样复现实验

[`external_example.py`](external_example.py) 是**独立的 Python 玩具出题程序**，仅用标准库对子集穷举，适用于随附的合法小型任务；它不是库的一部分，也不是验证器的依赖。它在四题中选择 `01、11`，把见证写到标准输出：

```sh
python3 external_example.py xor.task.json > my-proof.json
node check.cjs xor.task.json my-proof.json
python3 accept.py
```

[黑盒验收](accept.py) 每次都在新的临时目录中调用 Node，目录里**只有检查器、任务和证书**；该进程的 PATH 为空。它逐个删除四个下界见证、替换见证行、伪造标签、恢复禁题，并验证 k=0/1/3 等边界。还特意构造了一个陷阱：题对 `{a,b}` 的两题都不能删，但单题 `{c}` 本身已足够。检查器必须拒绝 `{a,b}` 的“最小”声明。

从源码重建：在工程根目录运行 `PATH="$HOME/.moon/bin:$PATH" python3 handoff/rebuild.py`。脚本只复制 `verify/` 的源码至临时目录，不带分析器、求解器或父工作区；编译后先执行黑盒验收，再写出 `handoff/check.cjs` 和打印其 SHA-256。第三方不必使用随附的出题程序；任何语言只要生成同样的格式即可。
