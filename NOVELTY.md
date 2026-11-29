# 复用与功能边界（2026-11-29，上海时间）

不主张发明机器教学、最小教学集或一般意义上的证书验证。本项目交付的是一次提交整张有限预测表后，可独立核验的**最短教材**或**不可区分竞争规则**。不通过改语言、模块名或界面把已有功能当作新功能。

本次实现不导入、不内置、不调用下列项目，也不提供与它们相同的入口：

| 已有实现 | 本项目因此不提供的能力 |
|---|---|
| [moonbit_constraint 0.1.0](https://download.mooncakes.io/user/mjfmjf879/moonbit_constraint/0.1.0.zip) | 不提供通用约束求解或最小集合覆盖。候选只按本表允许题下标、从短到长枚举。 |
| [moonconcept 0.1.3](https://download.mooncakes.io/user/Zh666-lab/moonconcept/0.1.3.zip) | 不提供概念格、属性蕴含或 `next_question`。一次调用只返回最短教材或一个不可区分规则。 |
| [moon_protocoldiff 0.1.2](https://download.mooncakes.io/user/btlqql/moon_protocoldiff/0.1.2.zip) | 不比较两个状态机，不返回一条最短区分输入。输入始终是整张规则表，输出是一组题。 |
| [moon-statelens 0.5.0](https://download.mooncakes.io/user/CaptainK-65/moon-statelens/0.5.0.zip) | 不连接黑盒，不发成员查询，不维护假设模型，也不根据反例修正模型。所有答案必须已经在表中。 |

## 目录复核

- 2026-11-30 00:10（上海时间）重新下载 [公开索引](https://mooncakes.io/api/v0/modules)，得到 **4,118** 个模块。相对前一份 4,117 模块快照有 7 个新增或版本变化、0 个移除；清单见 [registry-delta.json](registry-delta.json)。
- 检索“最小教学题集、教学维数、预测表证书”只命中本项目的 `teachset` 与 `teachverify`。上面四个相邻项目按各自公开源码入口核对，功能分别是集合覆盖、形式概念分析、协议区分和主动自动机学习。
- 定向检索不是对每个函数的人工语义证明。私有仓库、未索引版本和没有功能说明的实现不在这次结论内。
