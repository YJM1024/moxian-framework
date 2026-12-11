# 墨线框架入口

框架版本以仓库根目录 `VERSION` 为准，当前为 `v3.0.0`；`docs/framework/VERSION` 与其同值。本页说明框架的分层、目录入口与维护规则。

## 1 分层结构

框架按四层组织，另设历史归档。上层定骨架，下层补细节；下层与核心冲突时以核心为准。

| 层 | 位置 | 内容 |
|---|---|---|
| 顶层核心 | `FRAMEWORK-FLOW.md`、`CONCEPTS.md`、`ARTIFACTS.md`、`LONG-TERM-SPEC.md`、`TASK-STATUS.md` | 五份核心文件分工：流程骨架与执行矩阵、概念与名词、文件与产物规则、长期 spec、任务、开发任务与进度状态 |
| 角色层 | `roles/` | 八个角色共 8 份文件，每个角色一份 `<角色>.md` |
| 模板层 | `templates/change/`、`templates/long-term/`、`templates/artifacts/` | 变更 spec 六份、长期 spec 的 9 份模板（顶层、角色、分类三种 `INDEX`，五份 `FP-*.md`，一份主题文件 `topic.md`）、需求文档与状态快照两份 |
| 细则层 | `domains/`、`rules/`、`templates/engineering/` | 产品设计、前端、后端、测试四份角色工程规范，投入档位等工作规则，工程模板 |
| 历史层 | `archive/` | v3.0.0 之前的规则册、附录、角色索引、脚本与模板材料，只读 |

## 2 三阶段

写变更 spec、实现、回写长期 spec：项目经理接到需求后组织产品、设计、架构、测试写全变更 spec 并评审；前端与后端按 spec 实现，写单元与集成测试；验收通过后产品、设计、架构、测试把结论回写长期 spec 的对应角色树。

## 3 目录与入口

| 路径 | 职责 |
|---|---|
| `FRAMEWORK-FLOW.md` | 流程骨架：角色、执行矩阵、三阶段与总表；其余内容在下列四份专题文件里 |
| `CONCEPTS.md` | 概念与名词 |
| `ARTIFACTS.md` | 文件管理、文档命名与路径、全部文档清单、变更 spec 格式 |
| `LONG-TERM-SPEC.md` | 长期 spec 结构、模板与回写验收规则 |
| `TASK-STATUS.md` | 任务、开发任务与进度状态 |
| `README.md` | 本页 |
| `VERSION` | 框架版本号，与根 `VERSION` 一致 |
| `roles/` | 8 份角色文件，每个角色一份职责与流程说明 |
| `templates/README.md` | 模板索引与使用约定 |
| `templates/change/` | 变更 spec 六份模板 |
| `templates/long-term/` | 长期 spec 模板 9 份：顶层、角色、分类三种 `INDEX`，五份角色 `FP-*.md`，一份主题文件 `topic.md` |
| `templates/artifacts/` | 需求文档与状态快照两份模板 |
| `templates/engineering/` | 工程类模板，按任务需要取用 |
| `templates/workspace/` | 2 份工作区收口文书模板：复盘与长期技术债清单 |
| `templates/archive/` | 4 份历史模板，只读，不参与现行计数 |
| `domains/` | 四份角色工程规范 |
| `rules/` | 跨角色通用工作规则：1 份 `EFFORT.md` |
| `adapters/` | DeepSeek Harness 等执行环境的适配说明与参数 |
| `scripts/` | 框架工具，`new-change.ps1` 等，按需运行，不属于流程产物 |
| `specs/`（接入项目侧） | 变更 spec 放在 `specs/changes/<CHG-ID>/`；长期 spec 按角色树放在 `specs/contract/<角色>/`，入口 `INDEX.md`，顶层 `specs/contract/INDEX.md` 注册功能点 |
| `archive/` | 历史材料，只读，不参与现行流程；v2.5 角色工程规范在 `archive/domains-v2.5/` |
| `_draft/` | 历史草稿，只读，不作为执行依据 |

模板层现行 42 份，加 `templates/README.md` 索引共 43 个文件；历史模板 30 份在归档目录，不计入现行。固定产物是需求文档、状态快照与变更总账 `specs/INDEX.md` 三份。任务与状态由项目经理在上下文用进度表维护，字段是任务内容、开发详情、负责人、当前状态、开始时间、完成时间；状态快照只在本轮因阻塞结束或阶段收尾时整份覆盖写入；`specs/INDEX.md` 一行登记一个变更，写上变更编号、需求、当前状态、建立日期与 spec 目录，用来查这次变更的 spec 在哪、走到了哪一步。评审结论、验收结论、测试结果与回写验收结论走消息：评审结论写总体结论与问题，验收结论写结论、证据与问题，测试结果写测试范围、用例、结果与证据路径。

## 4 维护规则

1. 核心文件只有一套，五份分工固定。流程骨架只写在 `FRAMEWORK-FLOW.md`，其它文件只引用，不复制三阶段与角色职责；全部文档清单只写在 `ARTIFACTS.md`。
2. 冲突以核心为准。角色、模板、细则与核心冲突时先改下层；确需调整骨架时先改核心，再同步下层。
3. 执行角色读自己的角色文件与模板，不读核心文件；核心文件由维护者维护。
4. 不新增核心清单外的流程文档。新增产物或模板先改 `ARTIFACTS.md` 的全部文档清单，再建模板。
5. 版本号只在两处 `VERSION` 维护：根 `VERSION` 与 `docs/framework/VERSION` 同值；正文出现的版本字样只作展示，规则条数不写进正文。

## 5 变更记录与远端

版本变更见仓库根 `CHANGELOG.md`；远端为 `git@github.com:YJM1024/moxian-framework.git`，页面 <https://github.com/YJM1024/moxian-framework>。
