# 墨线框架入口

框架版本以仓库根目录 `VERSION` 为准，当前为 `v3.0.0`；`docs/framework/VERSION` 与其同值。本页说明框架的分层、目录入口与维护规则。

## 1 分层结构

框架按四层组织，另设历史归档。上层定骨架，下层补细节；下层与核心冲突时以核心为准。

| 层 | 位置 | 内容 |
|---|---|---|
| 顶层核心 | `FRAMEWORK-FLOW.md` | 三阶段流程、八角色职责、固定产物清单、文档骨架与执行矩阵，唯一核心 |
| 角色层 | `roles/` | 八个角色共 16 份文件，每个角色一份 `-prompt.md` 与一份 `-flow.md` |
| 模板层 | `templates/change/`、`templates/long-term/`、`templates/artifacts/` | 变更 spec 六份、长期 spec 的 9 份模板（顶层、角色、分类三种 `INDEX`，五份 `FP-*.md`，一份主题文件 `topic.md`）、任务与验收等过程产物八份 |
| 细则层 | `domains/`、`rules/`、`templates/engineering/` | 产品设计、前端、后端、测试四份角色工程规范，投入档位等工作规则，工程模板 |
| 历史层 | `archive/` | v2.5 及更早的规则册、附录、角色索引、脚本与材料，只读 |

## 2 三阶段

写变更 spec、实现、回写长期 spec：项目经理接到需求后组织产品、设计、架构、测试写全变更 spec 并评审；前端与后端按 spec 实现，写单元与集成测试；验收通过后产品、设计、架构、测试把结论回写长期 spec 的对应角色树。

## 3 目录与入口

| 路径 | 职责 |
|---|---|
| `FRAMEWORK-FLOW.md` | 流程核心：概念、文件位置、文档骨架、执行矩阵、三阶段与任务分层 |
| `README.md` | 本页 |
| `VERSION` | 框架版本号，与根 `VERSION` 一致 |
| `roles/` | 16 份角色文件，八个角色各一份职责提示与一份流程说明 |
| `templates/README.md` | 模板索引与使用约定 |
| `templates/change/` | 变更 spec 六份模板 |
| `templates/long-term/` | 长期 spec 模板 9 份：顶层、角色、分类三种 `INDEX`，五份角色 `FP-*.md`，一份主题文件 `topic.md` |
| `templates/artifacts/` | 需求、任务、状态、评审、验收与端到端报告八份模板 |
| `templates/engineering/` | 工程类模板，按任务需要取用 |
| `templates/workspace/` | 2 份工作区收口文书模板：复盘与长期技术债清单 |
| `templates/archive/` | 4 份历史模板，原位只读，不参与现行计数 |
| `domains/` | 四份角色工程规范 |
| `rules/` | 跨角色通用工作规则：`EFFORT.md`、`PRACTICE.md`、`ADOPTION.md` |
| `adapters/` | DeepSeek Harness 等执行环境的适配说明与参数 |
| `scripts/` | 框架工具，`new-change.ps1` 等，按需运行，不属于流程产物 |
| `specs/`（接入项目侧） | 变更 spec 放在 `specs/changes/<CHG-ID>/`；长期 spec 按角色树放在 `specs/contract/<角色>/`，入口 `INDEX.md`，顶层 `specs/contract/INDEX.md` 注册功能点 |
| `archive/` | 历史材料，只读，不参与现行流程；v2.5 角色工程规范在 `archive/domains-v2.5/` |
| `_draft/` | 历史草稿，只读，不作为执行依据 |

## 4 维护规则

1. 核心唯一。流程骨架只写在 `FRAMEWORK-FLOW.md`，其它文件只引用，不复制三阶段、角色职责与固定产物表。
2. 冲突以核心为准。角色、模板、细则与核心冲突时先改下层；确需调整骨架时先改核心，再同步下层。
3. 执行角色读自己的角色文件与模板，不读核心文件；核心文件由维护者维护。
4. 不新增核心清单外的流程文档。新增产物或模板先改 `FRAMEWORK-FLOW.md` 的固定产物清单，再建模板。
5. 版本号只在两处 `VERSION` 维护：根 `VERSION` 与 `docs/framework/VERSION` 同值；正文出现的版本字样只作展示，规则条数不写进正文。

## 5 变更记录与远端

版本变更见仓库根 `CHANGELOG.md`；远端为 `git@github.com:YJM1024/moxian-framework.git`，页面 <https://github.com/YJM1024/moxian-framework>。
