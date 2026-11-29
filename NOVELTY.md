# 复用与功能边界（2026-11-29，上海时间）

不主张发明机器教学、最小教学集、最小集合覆盖或一般意义上的证书验证。本项目交付的是在原始预测表上可直接核验的**教学上下界见证及不可区分见证**。不以换一个语言、模块名或界面当作新算法。

| 已有实现 | 重叠与处理 |
|---|---|
| [Poolmate](https://pages.cs.wisc.edu/~jerryzhu/machineteaching/) | 从题库搜索教学集已经存在。不移植其搜索方法，不声称首创该问题。 |
| [moonbit_constraint 0.1.0](https://download.mooncakes.io/user/mjfmjf879/moonbit_constraint/0.1.0.zip) | 已有最小集合覆盖。在分析模块复用，验证模块不依赖；不自行发布通用优化器。 |
| [moonconcept 0.1.3](https://download.mooncakes.io/user/Zh666-lab/moonconcept/0.1.3.zip) | `Exploration::next_question` 的交互式属性探索不在本项目范围。 |
| [moon_protocoldiff 0.1.2](https://download.mooncakes.io/user/btlqql/moon_protocoldiff/0.1.2.zip) | 为一对状态机给出区分串，并非覆盖整个候选规则表的最小题集。这里不做状态机搜索。 |

## 从旧快照到本次实现的复核

- 2026-11-28 的公开注册表快照有 4,076 个模块（包含标记撤回的模块）。此前基于发布包进行静态审查，并对机器教学的几种近邻查看具体实现。
- 2026-11-29 重新请求 [公开索引](https://mooncakes.io/api/v0/modules)，得到 **4,108** 个模块。按模块名和返回版本比较，有 **191 个新增或版本变化的项目**、0 个移除。当前索引 SHA-256 以及变更清单见 [registry-delta.json](registry-delta.json)。
- 对 191 个版本重新下载官方 ZIP，读取并扫描 9,617 个实现/文档文件，提取接口片段与哈希；对本项目核心术语的定向检索未命中。项目名称和接口也用于辨别一般命令行、图像处理、证明语言及资源计量等近邻。[源码证据](delta-evidence.json)；在本目录运行 `python3 audit_changes.py` 可重新检查同一批定版。
- 定向扫描不是所有函数的人工语义证明，当前范围内未见等价的端到端教学证书实现。没有排除所有语言、私有项目、历史版本、尚未索引的项目或无明显术语的实现。若后续出现等价模块，优先采用/互操作，不另外实现同一能力。
