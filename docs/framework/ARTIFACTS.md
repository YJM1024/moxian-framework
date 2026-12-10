# 文件与产物规范

## 一、文件管理规范

文件只放在下面这些位置，不另建存放目录。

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
│   └── STATUS.md
└── contract/
    ├── INDEX.md
    └── <角色>/
        └── INDEX.md
```

按用途把文件分成四类。需求类只有需求文档；变更 spec 类包括 `product.md`、`design.md`、`tech.md`、`frontend.md`、`backend.md`、`test.md`；状态类只有 `STATUS.md`，只在留痕或交接时写入当前进度表；长期 spec 类包括 `specs/contract/` 下的顶层 `INDEX.md` 与五个角色树，角色树内部的分层与功能点规则见 [`LONG-TERM-SPEC.md`](LONG-TERM-SPEC.md)。

任务索引、变更 spec 评审记录、验收报告、端到端报告与回写验收报告不再产出，均由回执消息承载；历史文件只读保留在 `docs/framework/archive/`，不再作为输入与产出。

每类文档按下面的骨架写，章节名与顺序固定，不自行增删。

| 文件 | 固定骨架 |
|---|---|
| `requirement.md` | 需求背景、目标、范围与非目标、需求点清单、约束与依赖、待确认 |
| `product.md`、`design.md`、`test.md` | 三部分：总体方案；本角色内容（产品写需求点与验收标准，设计写设计点与页面、交互说明，测试写测试点与用例）；回写层级 spec 方案 |
| `tech.md` | 变更目标与范围、总体架构与模块关系、接口与错误契约、共享数据与字段、状态与流程、跨前后端的决策与约束；第二部分是跨侧分工与依赖；不写文件级改动与实现步骤 |
| `frontend.md`、`backend.md` | 三部分：总体方案；流程点与开发任务拆分；回写层级 spec 方案。另写本侧细节与改动定位 |
| `STATUS.md` | 变更号、维护人、更新时间；进度表（任务内容、开发详情、负责人、当前状态、开始时间、完成时间）；五状态与并发规则说明 |

长期 spec 的骨架见 [`LONG-TERM-SPEC.md`](LONG-TERM-SPEC.md) 的「首部字段与骨架」一节，这里不重复。

任何文档只能放在上述路径，格式按骨架，不得自行增删章节；确需新增文档时先改本文件。

条件附件（`templates/engineering/` 与 `templates/workspace/` 下的模板）不属于固定产物；engineering 下的模板任务确需时按附件使用，workspace 下的模板按工作区规则放置，均不计入文档总数，也不视为新增流程文档。

## 二、变更 spec 格式与模板

变更 spec 六份模板放在 `docs/framework/templates/change/` 下，文件名与目标文件同名：`product.md`、`design.md`、`tech.md`、`frontend.md`、`backend.md`、`test.md`。写变更 spec 时按对应模板复制到 `specs/changes/<CHG-ID>/`，把 `<...>` 换成真实内容，删掉示例行与填写说明；模板只固定章节顺序与必填项，不限制句子写法。

每份模板开头固定五个字段，顺序与字段名不变：变更号、文件类型、owner 角色、输入文件、更新时间。变更号写 `CHG-<一级分类代码>-<三位序号>`，与本次变更目录一致；文件类型写 `product`、`design`、`tech`、`frontend`、`backend`、`test` 之一；owner 角色写实际写这份文件的角色；输入文件写这份 spec 依赖的上游文件路径，多个用顿号分隔；更新时间写 `YYYY-MM-DD`。

六份文件按角色分三种组织：产品、设计、测试是总体方案、本角色内容（需求点与验收标准 / 设计点与页面、交互说明 / 测试点与用例）与回写层级 spec 方案；`tech.md` 是总体方案与跨侧分工，第二部分只写流程点由哪一侧承接、接口交互点与联调顺序，不写实现步骤；`frontend.md`、`backend.md` 是总体方案、流程点与开发任务拆分、回写层级 spec 方案，开发任务由架构在本文件里拆分并给出任务 ID，单一改动可以不拆。

变更 spec 里的流程点沿用需求点编号 `REQ-<分类代码>-<三位序号>`，本次变更新增的需求点按功能分类从本次变更现有最大号往后排，阶段三回写时映射到功能点。开发任务由架构拆分时给出任务 ID，格式为 `TASK-<S1|S2|S3>-<三位序号>`，只在开发任务上使用；任务拆分与内容写在涉及侧 `frontend.md` 或 `backend.md` 的「流程点与任务拆分分配」一节，不建任务文件，项目经理不分配任务号。

变更 spec 只记录本次变更的结论与依据，不写讨论过程、试错记录与评审意见；评审结论与问题走回执消息，不写进任何一份 spec。

## 三、文档命名与路径约定

所有角色在三个阶段和每个步骤里，只要输入或输出是文档，都使用这一节给出的固定文件名或固定路径模式，禁止各自起名。项目经理派单时直接给出路径，各角色回执消息里写的也是同一个路径。

下表中的 `CHG-ID` 指本次变更编号，`<角色>` 指产品、设计、前端、后端、测试五个角色之一；`<分类代码>` 与编号的取值规则见本节末尾。

| 文档 | 路径或模式 | 产出角色 | 使用角色 |
|---|---|---|---|
| 需求文档 | `specs/changes/<CHG-ID>/requirement.md` | 需求方 | 产品、设计、架构 |
| 产品 spec | `specs/changes/<CHG-ID>/product.md` | 产品 | 项目经理、设计、架构、测试、验收 |
| 设计 spec | `specs/changes/<CHG-ID>/design.md` | 设计 | 项目经理、架构、测试、验收 |
| 架构 spec | `specs/changes/<CHG-ID>/tech.md`、`frontend.md`、`backend.md` | 架构 | 项目经理、前端、后端、测试、验收 |
| 测试 spec | `specs/changes/<CHG-ID>/test.md` | 测试 | 项目经理、验收 |
| 进度表 | `specs/changes/<CHG-ID>/STATUS.md`，首部写变更号、维护人、更新时间，正文是六列进度表，只在留痕或交接时写 | 项目经理 | 项目经理、验收 |
| 长期 spec 顶层索引 | `specs/contract/INDEX.md` | 架构 | 架构、各角色 |
| 长期产品 spec | 产品角色树，入口 `specs/contract/product/INDEX.md` | 产品 | 产品、设计、架构 |
| 长期设计 spec | 设计角色树，入口 `specs/contract/design/INDEX.md` | 设计 | 设计、架构 |
| 长期前端 spec | 前端角色树，入口 `specs/contract/frontend/INDEX.md` | 架构写内容，前端维护索引 | 架构、前端 |
| 长期后端 spec | 后端角色树，入口 `specs/contract/backend/INDEX.md` | 架构写内容，后端维护索引 | 架构、后端 |
| 长期测试 spec | 测试角色树，入口 `specs/contract/test/INDEX.md` | 测试 | 测试、验收 |

架构 spec 的三份是分层关系：`tech.md` 是金字塔尖，只写变更目标与范围、总体架构与模块关系、接口与错误契约、共享数据与字段、状态与流程、跨前后端的决策与约束，不写文件级改动、任务拆分与实现步骤；`frontend.md` 与 `backend.md` 是下一层，写本侧细节、改动定位与任务。只涉及一侧时，另一侧在 `tech.md` 里写明“本次不涉及”，不生成空的 `frontend.md` 或 `backend.md`。

命名规则如下。

1. `CHG-ID` 形如 `CHG-<一级分类代码>-<三位序号>`，例如 `CHG-F01-001`，同一个变更在所有目录、文档与派单里使用同一个编号。
2. `TASK-ID` 形如 `TASK-<S1|S2|S3>-<三位序号>`，例如 `TASK-S2-007`。`S1`、`S2`、`S3` 依次对应阶段一、阶段二、阶段三，序号在同一个变更内唯一；任务 ID 只用于开发任务，由架构拆分开发任务时给出。
3. 功能分类代码一级写作 `F01`，二级写作 `F0101`，三级写作 `F010101`，每级两位数字；一级分类代码同时作为变更号的第一段，分类目录名写作 `<代码>-<中文名>`，同一分类在五棵角色树里使用同一个代码。
4. 功能点编号形如 `FP-<分类代码>-<三位序号>`，需求点编号形如 `REQ-<分类代码>-<三位序号>`，都从 `001` 起，编号一经使用不再复用；同一功能点在五棵角色树里编号一致。
5. 文件名全部小写；表里给出的固定文件名按表中原样写，包括 `STATUS.md` 与各级 `INDEX.md`，不因这条规则改写大小写。其余文件名不使用中文、空格和临时后缀，`-v2`、`-new`、`-final`、`-draft` 这类写法不出现在文件名里。
6. 同一变更内文件名固定，不得按角色另起别名，也不得把同一份内容拆成两个文件分别维护。

本文件其它位置以及 [`FRAMEWORK-FLOW.md`](FRAMEWORK-FLOW.md) 的其它位置（包括总表）单独写出 `requirement.md`，或使用“产品 spec”“设计 spec”“架构 spec”“测试 spec”“长期 spec”等简称时，均指上表中对应行的固定文件与路径。

## 四、全部文档清单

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
| 进度表 | `specs/changes/<CHG-ID>/STATUS.md`，首部写变更号、维护人、更新时间，正文是六列进度表 | 留痕或交接时 | 项目经理 |
| 长期 spec 顶层索引 | `specs/contract/INDEX.md` | 建树时首次建立，阶段三 回写 | 架构 |
| 长期产品 spec | 产品角色树，入口 `specs/contract/product/INDEX.md` | 建树时首次建立，阶段三 回写 | 产品 |
| 长期设计 spec | 设计角色树，入口 `specs/contract/design/INDEX.md` | 建树时首次建立，阶段三 回写 | 设计 |
| 长期前端 spec | 前端角色树，入口 `specs/contract/frontend/INDEX.md` | 建树时首次建立，阶段三 回写 | 架构写内容，前端维护索引 |
| 长期后端 spec | 后端角色树，入口 `specs/contract/backend/INDEX.md` | 建树时首次建立，阶段三 回写 | 架构写内容，后端维护索引 |
| 长期测试 spec | 测试角色树，入口 `specs/contract/test/INDEX.md` | 建树时首次建立，阶段三 回写 | 测试 |

上表共 14 项文档，文档总数以此为准。回执走消息，不落成文件；代码文件与测试代码文件不在框架固定，由架构 spec 的改动定位表决定；除本表列出的文档外，任何角色不得自行新增流程文档。
