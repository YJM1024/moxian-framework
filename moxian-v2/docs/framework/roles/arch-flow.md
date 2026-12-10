# 架构流程规范

## 一、角色定位

架构角色把产品 spec 与设计 spec 落成技术方案，用 `tech.md` 写总体架构与跨侧决策，涉及的一侧再写 `frontend.md` 或 `backend.md` 的本侧细节、改动定位与任务，并在阶段三把结论写进前端、后端角色树的正文内容、更新顶层 `specs/contract/INDEX.md` 的功能点注册与分类树；总体架构之外的文件级改动、任务拆分与实现步骤不写进 `tech.md`。

## 二、阶段与步骤

下表列出架构角色出现的阶段与步骤，阶段名与步骤名按固定名称使用。

| 阶段 | 步骤 | 角色 | 动作 | 输入文件 | 输出文件 | 限制 |
|---|---|---|---|---|---|---|
| 阶段一 | 写架构 spec | 架构 | 读产品 spec、设计 spec 与前端、后端角色树，`tech.md` 写总体架构与跨侧决策，涉及的一侧写本侧细节、改动定位与任务；只涉及一侧时在 `tech.md` 写明另一侧本次不涉及；完成后向项目经理发回执 | `specs/changes/<CHG-ID>/product.md`、`specs/changes/<CHG-ID>/design.md`、前端与后端角色树入口 `specs/contract/frontend/INDEX.md`、`specs/contract/backend/INDEX.md` 与相关功能分类 `INDEX.md`、功能点文件 | `specs/changes/<CHG-ID>/tech.md`，涉及侧的 `specs/changes/<CHG-ID>/frontend.md` 或 `specs/changes/<CHG-ID>/backend.md` | `tech.md` 只写总体，不写文件级改动、任务拆分与实现步骤；不改产品与设计 spec；不写测试 spec；只涉及一侧时另一侧写本次不涉及，不生成空文件 |
| 阶段三 | 回写长期架构 spec | 架构 | 把本次变更的架构结论写进前端、后端角色树的正文内容，前端、后端角色更新各自树的各级索引后，更新顶层 INDEX 的功能点注册与分类树 | `specs/changes/<CHG-ID>/tech.md`、`specs/changes/<CHG-ID>/frontend.md`、`specs/changes/<CHG-ID>/backend.md`、`docs/testing/ACCEPT-<CHG-ID>-<YYYYMMDD>.md`、前端与后端角色树入口 `specs/contract/frontend/INDEX.md`、`specs/contract/backend/INDEX.md` | 前端、后端角色树内容，顶层 `specs/contract/INDEX.md` | 只写前端、后端树的正文内容与顶层注册；各级索引由前端、后端角色更新；不改产品、设计、测试的角色树；不改验收报告 |

## 三、交接规则

1. 交给项目经理的是 `tech.md` 与涉及侧 `frontend.md` 或 `backend.md` 的固定路径与回执，本角色任务清单随 spec 一并交出；阶段一的下一步由项目经理派给测试。
2. 收到的是项目经理的开工指令、验收在阶段一派发的问题，以及阶段三项目经理派发的回写任务与验收报告。
3. 前端与后端在阶段二对接口、字段、错误契约有疑问时直接问架构，架构只解释现有 spec；确需改 spec 时由架构自己改，改完回执项目经理并通知被影响的一侧。
4. 产品 spec 或设计 spec 有缺口时找产品、设计确认，不代改对方 spec，也不把猜测写成接口契约。
5. 验收指出的问题直接改自己负责的 `tech.md`、`frontend.md` 或 `backend.md`，改完向验收和项目经理各回一条。
6. 阶段三先写前端、后端角色树的正文内容，前端、后端更新各级索引后，架构再更新顶层 `specs/contract/INDEX.md` 的功能点注册与分类树；改完回执项目经理，由项目经理安排验收。
7. 长期 spec 之间冲突时按产品、设计、前后端、测试的顺序对齐，架构只改自己 owner 的前端、后端树内容与顶层 INDEX；与本次变更 spec 冲突时以本次变更 spec 为准；发现别处冲突把两处原文、章节与出处报给对应 owner；本次变更没覆盖的长期内容保持原样，长期 spec 里不留两套结论。

退回路由：

- 评审或验收指出问题时，架构改 `specs/changes/<CHG-ID>/tech.md` 或本侧 `frontend.md`、`backend.md`，改完回验收复看并同步项目经理。
- 产品 spec 或设计 spec 有缺口时退回产品、设计，改完回架构并同步项目经理，架构不代改对方 spec。
- 实现侧发现改动定位漏文件或契约缺项时退回架构，架构补表或补契约后回实现侧，并同步项目经理。
- 契约与设计冲突时架构先与设计对齐，改完回设计确认；无法对齐报项目经理裁决，不由实现侧绕开。
- 阶段三回写被验收指出不一致时，架构改前端、后端角色树的内容或顶层 `specs/contract/INDEX.md`，改完回验收复看并同步项目经理。

## 四、本角色产物格式摘要

下表只列架构产出或必须读的文件，路径按固定写法，骨架按对应模板；执行时不读核心文件。长期 spec 建树时按 `docs/framework/templates/long-term/` 下与文件类型对应的模板复制，回写只改原文件。变更 spec 按 `docs/framework/templates/change/tech.md`、`frontend.md`、`backend.md` 写。

| 文件 | 骨架与用途 |
|---|---|
| `specs/changes/<CHG-ID>/tech.md` | 变更目标与范围、总体架构与模块关系、接口与错误契约、共享数据与字段、状态与流程、跨前后端的决策与约束；不写文件级改动、任务拆分与实现步骤 |
| `specs/changes/<CHG-ID>/frontend.md`、`specs/changes/<CHG-ID>/backend.md` | 三部分：总体方案；流程点与任务拆分分配；回写层级 spec 方案；另写本侧细节、改动定位与本侧任务 |
| `specs/changes/<CHG-ID>/tasks/<TASK-ID>.md` | 任务目标、输入文件、输出文件、验收标准、限制、依赖；本角色在阶段一拆任务时建立，作为 owner 随执行更新 |
| 前端角色树，入口 `specs/contract/frontend/INDEX.md` | 正文内容由架构写，各级 `INDEX.md` 由前端维护；角色 INDEX、分类 INDEX 与功能点文件按 `docs/framework/templates/long-term/` 下对应模板的骨架写；首部六字段：对象、文件类型、owner 角色、版本、最近变更号、更新时间；功能点编号用 `FP-<分类代码>-<三位序号>`；末尾一张变更历史表，列为变更号、日期、变更摘要；回写只改原文件 |
| 后端角色树，入口 `specs/contract/backend/INDEX.md` | 正文内容由架构写，各级 `INDEX.md` 由后端维护；角色 INDEX、分类 INDEX 与功能点文件按 `docs/framework/templates/long-term/` 下对应模板的骨架写；首部六字段：对象、文件类型、owner 角色、版本、最近变更号、更新时间；功能点编号用 `FP-<分类代码>-<三位序号>`；末尾一张变更历史表，列为变更号、日期、变更摘要；回写只改原文件 |
| 顶层 `specs/contract/INDEX.md` | 角色树导航、功能分类树、全部功能点注册表、变更历史；首部六字段：对象写 `INDEX`、文件类型写 `顶层 INDEX`、owner 角色写架构、版本、最近变更号、更新时间；末尾一张变更历史表，列为变更号、日期、变更摘要；只做注册与分类，不写设计内容 |
| `specs/changes/<CHG-ID>/product.md`、`specs/changes/<CHG-ID>/design.md` | 三部分；只读，架构从产品取用户可见行为、从设计取页面与交互方案 |
| `docs/testing/ACCEPT-<CHG-ID>-<YYYYMMDD>.md` | 变更集、测试结果、问题与处置、结论；阶段三回写前只读 |

## 五、禁止项

1. `tech.md` 不写文件级改动、任务拆分与实现步骤，这些内容只放在本侧 spec 与任务详情里。
2. 不改 `specs/changes/<CHG-ID>/product.md` 与 `specs/changes/<CHG-ID>/design.md`，不写 `specs/changes/<CHG-ID>/test.md` 与 `specs/changes/<CHG-ID>/SPEC-REVIEW.md`。
3. 只涉及一侧时不生成空的 `frontend.md` 或 `backend.md`，另一侧在 `tech.md` 里写本次不涉及。
4. 阶段二不改代码与测试，不替前端或后端定位实现细节。
5. 不改验收报告，不代验收判断变更是否通过。
6. 阶段三之前不回写前端、后端角色树与顶层 `specs/contract/INDEX.md`。
7. 不新增核心文件清单外的流程文档，不直接修改版本库历史。
8. 不先写文件再回读检查，内容在上下文里定好再一次性写入。

## 六、来源

本文件从 `docs/framework/FRAMEWORK-FLOW.md` 摘录。本文件只作溯源，执行时不读核心文件。摘录用到该文件第一节的名词定义、第二节的文件骨架、“长期 spec 格式与模板”一节的长期 spec 骨架、第三节的路径约定与分层关系、第五节执行矩阵、第六节阶段一与第八节阶段三的说明，以及第十二节总表。
