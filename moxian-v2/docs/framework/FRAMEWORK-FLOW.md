# 框架流程参考

本文件是固定框架参考，记录从需求到交付的完整流程骨架、角色职责与产物划分。三阶段流程、角色分工、产物分层、验收与回写顺序固定不变，后续所有变更都按这份骨架执行；每个阶段与每个角色更细的输入输出细节可以继续细化与调整，调整时只动细节，不动骨架。

## 一、概念与名词

这一节定义流程里反复出现的词，每个词一句话，指明它指哪份文件或哪类动作。文中其它位置使用这些词时，都按这里的定义理解。

1. 需求文档是 `specs/changes/<CHG-ID>/requirement.md`，承载这个需求是什么的全部信息，需求分为产品需求与技术需求两类，是需求的唯一载体。
2. 产品需求是描述用户可见行为与结果的需求，产品角色读需求文档后把它写成产品 spec。
3. 技术需求是描述系统内部实现与接口契约的需求，架构角色据此写 `tech.md` 与前后端 spec。
4. 变更 spec 是本次变更的规格集合，由产品 spec、设计 spec、架构 spec、测试 spec 组成，同一变更下按角色各写一份。
5. 长期 spec（层级 spec）是跨变更持续维护的规格，放在 `specs/contract/<域代码>/` 下，变更结束后由对应角色回写，回写后的内容作为后续变更的输入。
6. 产品 spec 是 `specs/changes/<CHG-ID>/product.md`，写这次变更为用户做什么。
7. 设计 spec 是 `specs/changes/<CHG-ID>/design.md`，写页面、交互与组件方案。
8. 架构 spec 是 `tech.md`、`frontend.md`、`backend.md` 三份的合称，`tech.md` 只写总体架构与跨侧决策，`frontend.md` 与 `backend.md` 写本侧细节、改动定位与任务，只涉及一侧时不生成另一侧的文件。
9. 前端 spec 是 `frontend.md`，写前端这一侧的细节、改动定位与任务，前端角色按它写代码。
10. 后端 spec 是 `backend.md`，写后端这一侧的细节、改动定位与任务，后端角色按它写代码。
11. 测试 spec 是 `specs/changes/<CHG-ID>/test.md`，写用例、断言与测试点，测试角色按它执行，验收按它核对。
12. 流程点是需求点或功能点，是拆分任务与验收的最小单位，写在 spec 里，由设计点、前端点、开发点、测试点等任务承接。
13. 设计点是流程点里由设计角色承担的部分，结论写进设计 spec。
14. 前端点是流程点里由前端角色承担的部分，落在前端 spec 与代码改动上。
15. 开发点是流程点里由后端角色承担的部分，落在后端 spec 与代码改动上。
16. 测试点是流程点里由测试角色承担的部分，写在测试 spec 里并对应一组用例。
17. 任务是步骤下由某个角色完成的执行单元，编号为 `TASK-<S1|S2|S3>-<三位序号>`，详情写在 `tasks/<TASK-ID>.md`。
18. 阶段是流程的三个大段，依次为写变更 spec、实现、回写层级 spec。
19. 步骤是阶段内的顺序环节，每个步骤下按角色列出任务。
20. 角色是流程的参与方，共八个：项目经理、产品、设计、架构、前端、后端、测试、验收；项目经理负责派单、接收回执与进度安排，接收任务清单、建索引、维护状态并分发，不写 spec 正文，也不拆任务。
21. 回执是角色完成一步后发给项目经理的完成消息，走消息通道，不落成文件。
22. 状态是任务当前的进展标记，先由项目经理存在上下文里，需要留痕时才写进 `STATUS.md`。
23. 评审是验收角色在阶段一逐份检查变更 spec 的一致性，结论写进 `SPEC-REVIEW.md`。
24. 验收是验收角色按测试结果与证据判断变更是否满足要求，阶段二写验收报告，阶段三验收回写。
25. 回写是把本次变更形成的结论合并进长期 spec 的动作，阶段三由产品、设计、架构、测试各写自己那一份。

## 二、文件管理规范

文件只放在下面四个位置，不另建存放目录。

```
specs/
├── changes/<CHG-ID>/
│   ├── requirement.md
│   ├── product.md
│   ├── design.md
│   ├── tech.md
│   ├── frontend.md
│   ├── backend.md
│   ├── test.md
│   ├── TASKS.md
│   ├── STATUS.md
│   ├── SPEC-REVIEW.md
│   └── tasks/
│       └── <TASK-ID>.md
└── contract/<域代码>/
    ├── product.md
    ├── design.md
    ├── frontend.md
    ├── backend.md
    ├── test.md
    └── code-map.md

docs/
└── testing/
    ├── E2E-<CHG-ID>-<YYYYMMDD>.md
    ├── ACCEPT-<CHG-ID>-<YYYYMMDD>.md
    └── ACCEPT-WRITEBACK-<CHG-ID>-<YYYYMMDD>.md
```

按用途把文件分成七类。需求类只有需求文档；变更 spec 类包括 `product.md`、`design.md`、`tech.md`、`frontend.md`、`backend.md`、`test.md`；任务类包括 `TASKS.md` 与 `tasks/<TASK-ID>.md`；状态类只有 `STATUS.md`；评审类只有 `SPEC-REVIEW.md`；验收类包括 `docs/testing/` 下的三份报告；长期 spec 类包括 `specs/contract/<域代码>/` 下的六份。

每类文档按下面的骨架写，章节名与顺序固定，不自行增删。

| 文件 | 固定骨架 |
|---|---|
| `requirement.md` | 需求背景、目标、范围与非目标、需求点清单、约束与依赖、待确认 |
| 变更 spec（`product.md`、`design.md`、`frontend.md`、`backend.md`、`test.md`） | 三部分：总体方案；流程点与任务拆分分配；回写层级 spec 方案。每部分下按角色写必要小节；`frontend.md` 与 `backend.md` 另写本侧细节、改动定位与本侧任务 |
| `tech.md` | 变更目标与范围、总体架构与模块关系、接口与错误契约、共享数据与字段、状态与流程、跨前后端的决策与约束；不写文件级改动、不写任务拆分、不写实现步骤 |
| `TASKS.md` | 任务号、角色、阶段、步骤、状态、开工、结束、详情路径 |
| `tasks/<TASK-ID>.md` | 任务目标、输入文件、输出文件、验收标准、限制、依赖 |
| `STATUS.md` | 任务号、角色、状态、开工、结束 |
| `SPEC-REVIEW.md` | 评审范围、逐份结论、问题与责任人、总体结论 |
| 验收报告（`ACCEPT-` 与 `ACCEPT-WRITEBACK-`） | 变更集、测试结果、问题与处置、结论 |
| 端到端测试报告（`E2E-`） | 测试范围、用例与结果、失败项与证据路径 |
| 长期 spec（六份） | 当前有效内容、最近变更号 |

任何文档只能放在上述路径，格式按骨架，不得自行增删章节；确需新增文档时先改本文件。

条件附件（`templates/engineering/` 与 `templates/workspace/` 下的模板）不属于固定产物清单；engineering 下的模板任务确需时按附件使用，workspace 下的模板按工作区规则放置，均不计入固定产物项，也不视为新增流程文档。

## 变更 spec 格式与模板

变更 spec 六份模板放在 `docs/framework/templates/change/` 下，文件名与目标文件同名：`product.md`、`design.md`、`tech.md`、`frontend.md`、`backend.md`、`test.md`。写变更 spec 时按对应模板复制到 `specs/changes/<CHG-ID>/`，把 `<...>` 换成真实内容，删掉示例行与填写说明；模板只固定章节顺序与必填项，不限制句子写法。

每份模板开头固定五个字段，顺序与字段名不变：变更号、文件类型、owner 角色、输入文件、更新时间。变更号写 `CHG-<域代码>-<三位序号>`，与本次变更目录一致；文件类型写 `product`、`design`、`tech`、`frontend`、`backend`、`test` 之一；owner 角色写实际写这份文件的角色；输入文件写这份 spec 依赖的上游文件路径，多个用顿号分隔；更新时间写 `YYYY-MM-DD`。

六份文件都按三部分组织：总体方案；流程点与任务拆分分配；回写层级 spec 方案。`tech.md` 的第二部分是跨侧分工与依赖，只写流程点由哪一侧承接、接口交互点与联调顺序，不写任务号、任务详情与实现步骤，任务拆分放在涉及侧的 `frontend.md` 或 `backend.md` 里。

变更 spec 里的流程点沿用需求点编号 `REQ-<域代码>-<三位序号>`，本次变更新增的需求点从长期 `product.md` 现有最大号往后排，阶段三回写时并入长期 `product.md`。任务号按 `TASK-<S1|S2|S3>-<三位序号>` 编号，由项目经理汇总 `TASKS.md` 时统一分配，各角色在 spec 里先写任务名、角色、步骤、输入、输出与依赖，拿到任务号后再建 `tasks/<TASK-ID>.md`。

变更 spec 只记录本次变更的结论与依据，不写讨论过程、试错记录与评审意见；评审结论写 `SPEC-REVIEW.md`，不写进任何一份 spec。

## 长期 spec 格式与模板

长期 spec 一个能力域一套，跨变更持续维护。这一节规定六份文件的清单、首部字段、章节骨架、回写分工、冲突处理与模板位置，建域、回写与验收都按这一节执行。

### 文件清单

长期 spec 按域放在 `specs/contract/<域代码>/` 下，目录名用大写域代码，与 `CHG-ID` 的第二段一致。每个域固定六份文件：`product.md`、`design.md`、`frontend.md`、`backend.md`、`test.md`、`code-map.md`。六份缺一不可，也不新增第七份。

长期 spec 里没有 `tech.md`。总体架构与跨前后端的决策属于一次变更的判断，只写在 `specs/changes/<CHG-ID>/tech.md` 里；需要长期保留的技术契约分两处写，前端契约写进 `frontend.md`，后端契约写进 `backend.md`，两边都要遵守的约定在两份文件里各写一条并互相注明。

| 长期 spec | owner 角色 | 固定章节 |
|---|---|---|
| `product.md` | 产品 | 域定位与范围、需求点清单、业务规则与约束、非目标、决策与假设、变更历史 |
| `design.md` | 设计 | 设计原则、页面与流程、组件与状态、空态、加载、错误、权限、令牌与可访问性、设计约束、变更历史 |
| `frontend.md` | 架构 | 前端结构与模块地图、页面与路由、状态与数据流、接口消费、组件清单、构建与运行、已知约束、变更历史 |
| `backend.md` | 架构 | 模块与文件地图、接口契约索引、数据模型与迁移、错误码与错误信封、依赖与外部服务、已知约束、变更历史 |
| `test.md` | 测试 | 测试策略、用例矩阵索引、覆盖范围与缺口、真机与端到端说明、变更历史 |
| `code-map.md` | 架构 | 总表、按模块分节、变更历史 |

六份模板统一放在 `docs/framework/templates/long-term/` 下，文件名与目标文件同名，路径为 `docs/framework/templates/long-term/<文件名>`。建域时按模板复制一份到 `specs/contract/<域代码>/`，把 `<...>` 换成真实内容，删掉示例行与填写说明；回写在原文件上改，不重新抄模板。

`product.md` 的需求点编号形如 `REQ-<域代码>-<三位序号>`，从 `001` 起，编号一经使用不再复用。需求点清单里的验收标准索引写 `test.md` 用例矩阵中对应的验收标准编号，多个编号用顿号分隔。

### 首部字段

每份长期 spec 开头固定六个字段，顺序与字段名不变：

| 字段 | 取值规则 |
|---|---|
| 域代码 | 用大写字母，例如 `ORDER`，与目录名、`CHG-ID` 第二段一致 |
| 文件类型 | `product`、`design`、`frontend`、`backend`、`test`、`code-map` 之一，与文件名对应 |
| owner 角色 | 产品、设计、架构、测试之一，只有 owner 改这份文件 |
| 版本 | 写成 `v<主版本>.<次版本>`，建域为 `v1.0`；回写递增次版本，章节骨架变化递增主版本 |
| 最近变更号 | 形如 `CHG-ORDER-001`，与变更历史表最后一行的变更号相同 |
| 更新时间 | 写成 `YYYY-MM-DD`，取回写当天日期 |

### 内容与变更历史

每份长期 spec 只记录当前有效的内容，不写过程。讨论、试错、评审意见、任务进度、被否决的方案都不进长期 spec。过期的规则直接改成新规则，不保留旧值。需求点失效时把状态改成「已废弃」并保留那一行，编号不复用；其余内容过期直接删除。

每份文件末尾只有一张变更历史表，表头固定为变更号、日期、变更摘要：

| 变更号 | 日期 | 变更摘要 |
|---|---|---|
| `CHG-<域代码>-<三位序号>` | `YYYY-MM-DD` | 一句话写清这次回写改了什么 |

变更历史只追加，不改旧行、不删行；摘要写一句话，讲改动结论，不讲过程。

### 回写规则

阶段三验收通过后，四个角色按 owner 回写自己的文件：产品写 `product.md`，设计写 `design.md`，架构写 `frontend.md`、`backend.md` 与 `code-map.md`，测试写 `test.md`。验收角色只写回写验收报告 `docs/testing/ACCEPT-WRITEBACK-<CHG-ID>-<YYYYMMDD>.md`，不改任何长期 spec；回写内容不对时退回 owner 修改。

回写的输入是本次变更的 spec、验收报告结论与现有长期 spec，输出是只保留当前有效内容的六份文件。每次回写同时更新首部的版本、最近变更号、更新时间，并在变更历史追加一行。

### 冲突规则

变更 spec 与长期 spec 冲突时，以本次变更 spec 为准，回写时把长期 spec 改成与变更 spec 一致；本次变更没覆盖的长期内容保持原样。

长期 spec 之间冲突时，以 `product.md` 为源头，`design.md` 先与产品对齐，`frontend.md` 与 `backend.md` 再与设计、产品对齐，`test.md` 最后按前面的结论对齐。

发现冲突的角色把两处原文、所在章节与出处报给对应 owner，由 owner 在自己的文件里定稿；下游 owner 拿到定稿后再对齐。长期 spec 里不留两套结论。

## 三、文档命名与路径约定

所有角色在三个阶段和每个步骤里，只要输入或输出是文档，都使用这一节给出的固定文件名或固定路径模式，禁止各自起名。项目经理派单时直接给出路径，各角色回执里写的也是同一个路径。

下表中的 `CHG-ID` 指本次变更编号，`域代码` 指长期 spec 所属能力域的代码，两者的取值规则见本节末尾。

| 文档 | 路径或模式 | 产出角色 | 使用角色 |
|---|---|---|---|
| 需求文档 | `specs/changes/<CHG-ID>/requirement.md` | 需求方 | 项目经理、产品、设计、架构 |
| 产品 spec | `specs/changes/<CHG-ID>/product.md` | 产品 | 项目经理、设计、架构、测试、验收 |
| 设计 spec | `specs/changes/<CHG-ID>/design.md` | 设计 | 项目经理、架构、测试、验收 |
| 架构 spec | `specs/changes/<CHG-ID>/tech.md`、`frontend.md`、`backend.md` | 架构 | 项目经理、前端、后端、测试、验收 |
| 测试 spec | `specs/changes/<CHG-ID>/test.md` | 测试 | 项目经理、验收 |
| 变更 spec 评审 | `specs/changes/<CHG-ID>/SPEC-REVIEW.md` | 验收 | 项目经理、产品、设计、架构、测试 |
| 任务索引 | `specs/changes/<CHG-ID>/TASKS.md` | 项目经理 | 项目经理、各执行角色 |
| 任务详情 | `specs/changes/<CHG-ID>/tasks/<TASK-ID>.md`，一个任务一个文件 | 对应角色 | 该任务 owner、项目经理 |
| 统一状态 | `specs/changes/<CHG-ID>/STATUS.md`，只在必须留痕时写一次 | 项目经理 | 项目经理、验收 |
| 验收报告 | `docs/testing/ACCEPT-<CHG-ID>-<YYYYMMDD>.md` | 验收 | 项目经理 |
| 端到端测试报告 | `docs/testing/E2E-<CHG-ID>-<YYYYMMDD>.md` | 测试 | 项目经理、验收 |
| 回写验收报告 | `docs/testing/ACCEPT-WRITEBACK-<CHG-ID>-<YYYYMMDD>.md` | 验收 | 项目经理、产品、设计、架构、测试 |
| 长期产品 spec | `specs/contract/<域代码>/product.md` | 产品 | 产品、设计、架构 |
| 长期设计 spec | `specs/contract/<域代码>/design.md` | 设计 | 设计、架构 |
| 长期架构 spec | `specs/contract/<域代码>/frontend.md`、`backend.md`、`code-map.md` | 架构 | 架构、前端、后端 |
| 长期测试 spec | `specs/contract/<域代码>/test.md` | 测试 | 测试、验收 |

架构 spec 的三份是分层关系：`tech.md` 是金字塔尖，只写变更目标与范围、总体架构与模块关系、接口与错误契约、共享数据与字段、状态与流程、跨前后端的决策与约束，不写文件级改动、任务拆分与实现步骤；`frontend.md` 与 `backend.md` 是下一层，写本侧细节、改动定位与任务。只涉及一侧时，另一侧在 `tech.md` 里写明“本次不涉及”，不生成空的 `frontend.md` 或 `backend.md`。

命名规则如下。

1. `CHG-ID` 形如 `CHG-<域代码>-<三位序号>`，例如 `CHG-ORDER-001`，同一个变更在所有目录、文档与派单里使用同一个编号。
2. `TASK-ID` 形如 `TASK-<S1|S2|S3>-<三位序号>`，例如 `TASK-S2-007`。`S1`、`S2`、`S3` 依次对应阶段一、阶段二、阶段三，序号在同一个变更内唯一。
3. 域代码使用大写字母，例如 `ORDER`、`AUTH`、`PAY`，同一能力域在变更 spec 与长期 spec 里使用同一个域代码。
4. 文件名全部小写；表里给出的固定文件名按表中原样写，包括 `TASKS.md`、`STATUS.md`、`SPEC-REVIEW.md` 与 `E2E-`、`ACCEPT-` 开头的报告名，不因这条规则改写大小写。其余文件名不使用中文、空格和临时后缀，`-v2`、`-new`、`-final`、`-draft` 这类写法不出现在文件名里。
5. 验收报告、端到端测试报告与回写验收报告文件名里的日期是生成当天的八位数字，写作 `YYYYMMDD`。
6. 同一变更内文件名固定，不得按角色另起别名，也不得把同一份内容拆成两个文件分别维护。

本文件其它位置（包括总表）单独写出 `requirement.md`，或使用“产品 spec”“设计 spec”“架构 spec”“测试 spec”“长期 spec”等简称时，均指上表中对应行的固定文件与路径。

## 四、固定产物清单

流程中会生成的文档只有下表列出的这些，表以外的名字不使用。名字与路径按表固定，各角色不得另起名字。

| 产物 | 固定路径或模式 | 产出步骤 | 产出角色 |
|---|---|---|---|
| 需求文档 | `specs/changes/<CHG-ID>/requirement.md` | 阶段一 受理与收清单 | 需求方 |
| 产品 spec | `specs/changes/<CHG-ID>/product.md` | 阶段一 写产品 spec | 产品 |
| 设计 spec | `specs/changes/<CHG-ID>/design.md` | 阶段一 写设计 spec | 设计 |
| 架构 spec（技术方案） | `specs/changes/<CHG-ID>/tech.md` | 阶段一 写架构 spec | 架构 |
| 架构 spec（前端契约） | `specs/changes/<CHG-ID>/frontend.md` | 阶段一 写架构 spec，涉及该侧时 | 架构 |
| 架构 spec（后端契约） | `specs/changes/<CHG-ID>/backend.md` | 阶段一 写架构 spec，涉及该侧时 | 架构 |
| 测试 spec | `specs/changes/<CHG-ID>/test.md` | 阶段一 写测试 spec | 测试 |
| 任务索引 | `specs/changes/<CHG-ID>/TASKS.md` | 阶段一 受理与收清单，随任务清单补行 | 项目经理 |
| 任务详情 | `specs/changes/<CHG-ID>/tasks/<TASK-ID>.md` | 阶段一 各角色拆任务时建立，阶段二、阶段三随执行更新 | 对应任务 owner |
| 统一状态 | `specs/changes/<CHG-ID>/STATUS.md` | 收尾、交接或跨会话留痕时 | 项目经理 |
| 变更 spec 评审 | `specs/changes/<CHG-ID>/SPEC-REVIEW.md` | 阶段一 评审变更 spec | 验收 |
| 端到端测试报告 | `docs/testing/E2E-<CHG-ID>-<YYYYMMDD>.md` | 阶段二 写端到端与真机实测 | 测试 |
| 验收报告 | `docs/testing/ACCEPT-<CHG-ID>-<YYYYMMDD>.md` | 阶段二 整体验收 | 验收 |
| 回写验收报告 | `docs/testing/ACCEPT-WRITEBACK-<CHG-ID>-<YYYYMMDD>.md` | 阶段三 验收回写 | 验收 |
| 长期产品 spec | `specs/contract/<域代码>/product.md` | 建域时首次建立，阶段三 回写 | 产品 |
| 长期设计 spec | `specs/contract/<域代码>/design.md` | 建域时首次建立，阶段三 回写 | 设计 |
| 长期前端 spec | `specs/contract/<域代码>/frontend.md` | 建域时首次建立，阶段三 回写 | 架构 |
| 长期后端 spec | `specs/contract/<域代码>/backend.md` | 建域时首次建立，阶段三 回写 | 架构 |
| 长期代码地图 | `specs/contract/<域代码>/code-map.md` | 建域时首次建立，阶段三 回写 | 架构 |
| 长期测试 spec | `specs/contract/<域代码>/test.md` | 建域时首次建立，阶段三 回写 | 测试 |

回执走消息，不落成文件；代码文件与测试代码文件不在框架固定，由架构 spec 的改动定位表决定；除本表列出的文档外，任何角色不得自行新增流程文档。

## 五、执行矩阵

下表按阶段、步骤、角色列出执行关系，一行是一个角色在一个步骤里的动作。除阶段三的四项回写可以同时派发外，步骤按表中顺序执行，前一步骤的回执是后一步骤的输入。

矩阵里的“输出文件”只写确定会生成的文件，不写推测的代码文件名。

| 阶段 | 步骤 | 角色 | 动作 | 输入文件 | 输出文件 | 限制 |
|---|---|---|---|---|---|---|
| 阶段一 | 受理与收清单 | 项目经理 | 接收各角色任务清单，建索引，维护状态与分发 | `specs/changes/<CHG-ID>/requirement.md` | `specs/changes/<CHG-ID>/TASKS.md` | 不拆任务、不写任务详情 |
| 阶段一 | 写产品 spec | 产品 | 读需求与长期产品 spec，写本次变更的产品 spec | `requirement.md`、`specs/contract/<域代码>/product.md` | `specs/changes/<CHG-ID>/product.md` | 不读代码；不改需求文档；不写设计与架构 spec |
| 阶段一 | 写设计 spec | 设计 | 按产品 spec 与长期设计 spec 写设计 spec | `specs/changes/<CHG-ID>/product.md`、`specs/contract/<域代码>/design.md` | `specs/changes/<CHG-ID>/design.md` | 不改产品 spec；不写实现代码；不定接口契约 |
| 阶段一 | 写架构 spec | 架构 | `tech.md` 写总体架构与跨侧决策，涉及侧写本侧细节、改动定位与任务 | `product.md`、`design.md`、`specs/contract/<域代码>/frontend.md`、`backend.md` | `specs/changes/<CHG-ID>/tech.md`，涉及侧的 `frontend.md` 或 `backend.md` | `tech.md` 只写总体，不写文件级改动、任务拆分与实现步骤；不改产品与设计 spec；不写测试 spec；只涉及一侧时另一侧在 `tech.md` 写“本次不涉及”，不生成空文件 |
| 阶段一 | 写测试 spec | 测试 | 按架构 spec 与长期测试 spec 写测试 spec | `specs/changes/<CHG-ID>/tech.md`、涉及侧的 `frontend.md` 或 `backend.md`、`specs/contract/<域代码>/test.md` | `specs/changes/<CHG-ID>/test.md` | 不改业务代码；不改产品、设计、架构 spec |
| 阶段一 | 评审变更 spec | 验收 | 评审变更 spec 全部文档，结论写评审记录 | 变更 spec 全部文档 | `specs/changes/<CHG-ID>/SPEC-REVIEW.md` | 不改任何 spec；只出问题与结论 |
| 阶段二 | 派发实现任务 | 项目经理 | 按任务索引派发前端与后端任务 | `specs/changes/<CHG-ID>/TASKS.md` | 无新增文档，回执留在上下文 | 不写代码；不改 spec；不读任务详情正文 |
| 阶段二 | 改代码并写单元、集成测试 | 前端、后端 | 按各自一侧的架构 spec 改代码，写单元与集成测试并跑通 | `specs/changes/<CHG-ID>/frontend.md` 或 `backend.md`、`test.md` | 改动后的代码文件、单元测试文件、集成测试文件 | 不改对方一侧代码；不改 spec；不改测试验收标准；不改验收报告 |
| 阶段二 | 写端到端与真机实测 | 测试 | 按测试 spec 写端到端用例、做真机实测并出报告 | `specs/changes/<CHG-ID>/test.md`、构建产物 | 端到端用例文件、`docs/testing/E2E-<CHG-ID>-<YYYYMMDD>.md` | 不改业务代码；不改 spec；不把未跑项写成通过 |
| 阶段二 | 整体验收 | 验收 | 验收实现与测试结果，写验收报告 | 实现代码与测试结果、证据路径 | `docs/testing/ACCEPT-<CHG-ID>-<YYYYMMDD>.md` | 不改任何 spec；不改代码与测试；不代写任务详情 |
| 阶段三 | 派发回写 | 项目经理 | 给产品、设计、架构、测试派回写任务 | `specs/changes/<CHG-ID>/TASKS.md`、验收报告 | 无新增文档 | 不写长期 spec；不改验收报告 |
| 阶段三 | 回写长期产品 spec | 产品 | 把本次变更的产品结论回写进长期产品 spec | 本次变更 spec、验收报告、`specs/contract/<域代码>/product.md` | `specs/contract/<域代码>/product.md` | 只改产品长期 spec；不改设计、架构、测试的长期 spec；不改验收报告 |
| 阶段三 | 回写长期设计 spec | 设计 | 把本次变更的设计结论回写进长期设计 spec | 本次变更 spec、验收报告、`specs/contract/<域代码>/design.md` | `specs/contract/<域代码>/design.md` | 只改设计长期 spec；不改产品、架构、测试的长期 spec；不改验收报告 |
| 阶段三 | 回写长期架构 spec | 架构 | 把本次变更的架构结论回写进长期架构 spec | 本次变更 spec、验收报告、`specs/contract/<域代码>/frontend.md`、`backend.md`、`code-map.md` | `specs/contract/<域代码>/frontend.md`、`backend.md`、`code-map.md` | 只改架构长期 spec；不改产品、设计、测试的长期 spec；不改验收报告 |
| 阶段三 | 回写长期测试 spec | 测试 | 把本次变更的测试结论回写进长期测试 spec | 本次变更 spec、验收报告、`specs/contract/<域代码>/test.md` | `specs/contract/<域代码>/test.md` | 只改测试长期 spec；不改产品、设计、架构的长期 spec；不改验收报告 |
| 阶段三 | 验收回写 | 验收 | 验收回写内容，写回写验收报告 | 回写后的长期 spec、本次变更 spec | `docs/testing/ACCEPT-WRITEBACK-<CHG-ID>-<YYYYMMDD>.md` | 不改任何 spec；只出结论 |

## 六、阶段一：写变更 spec

阶段一从项目经理接到需求开始，到变更 spec 通过验收结束。这个阶段由产品、设计、架构、测试、验收与项目经理参与，前端与后端在阶段二才进入。

1. 产品需求：项目经理给产品角色发指令。产品读取需求文档 `specs/changes/<CHG-ID>/requirement.md`，参考长期产品 spec `specs/contract/<域代码>/product.md`，产出本次变更的产品 spec `specs/changes/<CHG-ID>/product.md`，写完后向项目经理发回执。
2. 设计：项目经理收到产品回执后给设计角色发指令。设计根据产品 spec 与长期设计 spec `specs/contract/<域代码>/design.md`，产出设计 spec `specs/changes/<CHG-ID>/design.md`，完成后向项目经理发回执。
3. 技术需求：本次属于技术需求时，项目经理给架构角色发指令。架构依据产品 spec 与设计 spec 产出架构 spec：`specs/changes/<CHG-ID>/tech.md` 写总体架构与跨侧决策，涉及的一侧再写 `specs/changes/<CHG-ID>/frontend.md` 或 `backend.md` 的本侧细节、改动定位与任务，只涉及一侧时在 `tech.md` 里写明另一侧“本次不涉及”，不生成空文件。
4. 测试 spec：架构拆分完成并向项目经理发回执后，项目经理让测试角色产出测试 spec `specs/changes/<CHG-ID>/test.md`。测试 spec 可以参考并结合长期测试 spec `specs/contract/<域代码>/test.md`，产出结果要保证能够回写。
5. 交回与评审：测试角色把测试 spec 交回项目经理。项目经理安排验收角色评审变更 spec 里的全部文档，评审结论写进 `specs/changes/<CHG-ID>/SPEC-REVIEW.md`，保证不同 spec 之间一致。
6. 问题处理：验收发现问题时，验收角色直接把问题发给对应角色修改，不经过项目经理。
7. 变更 spec 必须满足两点要求。第一，有一个整体的方案设计。第二，讲清楚对应的流程点，流程点是需求点或功能点，并把流程点进一步细拆为设计点、前端点、开发点、测试点等任务。任务内容由各角色在自己的 spec 里拆好，直接交给项目经理；项目经理只接收清单、建 `specs/changes/<CHG-ID>/TASKS.md` 索引、维护状态与分发，不拆任务、不写任务详情。
8. 写 spec 本身算执行。到了后续开发阶段只有前端与后端参与，没有产品与设计角色的事。
9. 每个变更 spec 文档包含三部分：总体方案；流程点或任务的拆分与分配；回写层级 spec 的方案。

## 七、阶段二：实现

1. 变更 spec 写完并通过验收角色验收后，项目经理给前端与后端发任务。
2. 前端与后端按各自一侧的架构 spec（`frontend.md` 或 `backend.md`）里的变更写代码，写单元测试并保证通过，写集成测试并保证通过，完成后向项目经理发回执。
3. 测试：项目经理收到回执后安排测试角色测试。测试角色按测试 spec `specs/changes/<CHG-ID>/test.md` 编写端到端测试与真机实测，测试通过并验收通过后向项目经理发回执。
4. 不通过的处理：测试不通过时，测试角色直接给对应的前端或后端发消息，让他们处理，不经过项目经理。
5. 整体验收：整体验收由验收角色实施，验收结论写在验收报告 `docs/testing/ACCEPT-<CHG-ID>-<YYYYMMDD>.md` 里。

## 八、阶段三：回写层级 spec

1. 整体验收通过后进入回写阶段。项目经理同时给产品、设计、架构、测试四个角色下发回写任务。
2. 四个角色按“文档命名与路径约定”一节表格里对应的路径回写长期 spec：产品写 `specs/contract/<域代码>/product.md`，设计写 `specs/contract/<域代码>/design.md`，架构写 `specs/contract/<域代码>/frontend.md`、`backend.md`、`code-map.md`，测试写 `specs/contract/<域代码>/test.md`。全部回写完成后，项目经理安排验收角色验收回写内容是否正确。
3. 验收完成，所有任务结束。

## 九、任务分层与项目经理状态

这一节规定任务怎么分层、清单与详情放在哪里、项目经理维护到什么程度，所有角色按这一节交付任务清单与任务详情。

1. 任务按三层组织：最上面是三个阶段，每个阶段分为若干步骤，每个步骤下按角色列出对应任务。每个参与某一步骤的角色在该步骤下都有对应任务，任务号里带着所属阶段，任务在索引里同时记着角色与步骤。
2. 任务清单交项目经理。各角色把 spec 里拆好的任务交给项目经理，项目经理汇总成任务索引 `specs/changes/<CHG-ID>/TASKS.md`；每个任务的详情写在 `specs/changes/<CHG-ID>/tasks/<TASK-ID>.md`，一个任务一个文件。`TASKS.md` 只做索引，字段固定为任务号、角色、阶段、步骤、状态、开工、结束、详情路径，开工与结束写日期和时刻，尚未发生的留空。项目经理不拆任务、不写任务详情，只接收清单、建索引、维护状态与分发。
3. 项目经理的上下文只维护任务的七项状态：任务号、角色、阶段、步骤、状态、开工、结束，不读任务详情正文。分发任务时只给 owner 该任务的详情路径，不转述详情内容，也不附带其它任务的详情。
4. 状态先放在项目经理的上下文里，只有收尾、交接或跨会话必须留痕时，才把当前快照一次写入 `specs/changes/<CHG-ID>/STATUS.md`。写入的是写入时刻的完整快照，不逐条追加，也不在每个步骤结束时刷新。
5. 任务详情由对应角色写，项目经理不写也不改详情内容。详情写清该任务的输入、范围、验收标准、证据位置与完成情况；需要修改时由 owner 自己改，项目经理只在 `TASKS.md` 里更新状态与开工、结束时间。

## 十、上下文优先与一次写入

这一节的要求所有角色必须遵守。

1. 写代码文件、测试文件、文档文件时，必须先在上下文里把全部内容确定好，验证是否符合规范，再写入文件。
2. 不允许先写文件、再读文件检查规范、发现问题再改，也不允许写一次检查一次。
3. 把上下文当成缓存：能在上下文里做完的事情先在上下文里做完，再一次性写入，避免反复读写文件带来的上下文开销。
4. 项目经理把所有事项和工作项列出来后，状态先保存在上下文里，只有必须写入时才写文件，避免操作文件数量过多、频率过高。

## 十一、固定与可变

1. 三阶段流程、角色职责、产物划分、验收与回写顺序固定不变。
2. 每个阶段、每个角色的具体输入输出细节，后续可以继续细化与调整。

## 十二、总表

| 阶段 | 角色 | 输入 | 产出 | 下一步 |
|---|---|---|---|---|
| 阶段一 | 项目经理 | 需求 | 各角色派单 | 收到产品回执后派设计 |
| 阶段一 | 产品 | 项目经理指令、`requirement.md`、长期产品 spec | 产品 spec | 回执项目经理 |
| 阶段一 | 设计 | 产品 spec、长期设计 spec | 设计 spec | 回执项目经理 |
| 阶段一 | 架构 | 产品 spec、设计 spec | 架构 spec（`tech.md` 与涉及侧的 `frontend.md` 或 `backend.md`） | 回执项目经理 |
| 阶段一 | 测试 | 架构回执、长期测试 spec | 测试 spec | 交回项目经理 |
| 阶段一 | 验收 | 变更 spec 全部文档 | 评审结论（`SPEC-REVIEW.md`） | 问题直达对应角色，通过后进入阶段二 |
| 阶段二 | 项目经理 | 变更 spec 验收通过 | 前后端任务 | 收到回执后安排测试 |
| 阶段二 | 前端、后端 | 项目经理任务、架构 spec | 代码、单元测试、集成测试 | 回执项目经理 |
| 阶段二 | 测试 | 前后端回执、测试 spec | 端到端测试、真机实测 | 不通过直达前后端，通过后回执项目经理 |
| 阶段二 | 验收 | 实现与测试结果 | 整体验收结论 | 通过后进入阶段三 |
| 阶段三 | 项目经理 | 整体验收通过 | 回写任务 | 安排验收角色验收回写 |
| 阶段三 | 产品、设计、架构、测试 | 项目经理回写任务、本次变更 | 更新后的长期 spec | 交由验收角色验收 |
| 阶段三 | 验收 | 回写内容 | 回写验收结论 | 验收完成，任务结束 |
