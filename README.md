# 墨线框架 v3.0.0

墨线是一套面向单机、多智能体协作的规格驱动开发框架，用中文文档固定从需求到交付的流程骨架、八个角色的分工与产物路径。它不绑定某个产品或代码仓，接入方在自己的仓里按 `specs/changes/` 与 `specs/contract/` 放置产物，按本仓给出的骨架推进。

当前版本 `v3.0.0`，版本号以根目录 `VERSION` 与 `docs/framework/VERSION` 两处为准，正文与变更记录中的版本字样只作展示。远端为 `git@github.com:YJM1024/moxian-framework.git`，页面 <https://github.com/YJM1024/moxian-framework>，分支 `main`。

## 结构

框架按金字塔组织，上层定骨架，下层补细节。

| 层 | 位置 | 内容 |
|---|---|---|
| 核心 | `docs/framework/FRAMEWORK-FLOW.md`、`docs/framework/ARTIFACTS.md`、`docs/framework/LONG-TERM-SPEC.md`、`docs/framework/CONCEPTS.md`、`docs/framework/TASK-STATUS.md` | `FRAMEWORK-FLOW.md` 管流程骨架与执行矩阵，`ARTIFACTS.md` 管文件与产物规则，`LONG-TERM-SPEC.md` 管长期 spec，`CONCEPTS.md` 管名词，`TASK-STATUS.md` 管任务、开发任务与进度状态 |
| 角色 | `docs/framework/roles/` | 八个角色共 8 份文件 |
| 模板 | `docs/framework/templates/` | `change/`、`long-term/`、`artifacts/` 三套流程模板，现行 42 份，加索引 43 个文件，历史件 30 份，不计入现行计数 |
| 细则 | `docs/framework/domains/`、`docs/framework/rules/`、`docs/framework/templates/engineering/` | 四份角色工程规范、投入档位与工程模板 |
| 历史 | `docs/framework/archive/` | v3.0.0 之前的材料，只读 |

固定产物是需求文档与状态快照两份。任务与状态由项目经理在上下文用进度表维护，任务拆分与内容写在各角色变更 spec 的「流程点与任务拆分分配」一节；状态快照只在本轮因阻塞结束或阶段收尾时整份覆盖写，正文是六列进度表；评审、验收、端到端测试与回写验收的结论走消息，不落成文件。

## 目录入口

| 路径 | 用途 |
|---|---|
| `README.md` | 本页，仓库入口 |
| `CHANGELOG.md` | 版本变更记录 |
| `VERSION` | 当前版本号，一行 |
| `docs/framework/README.md` | 框架入口，分层、目录与维护规则 |
| `docs/framework/FRAMEWORK-FLOW.md` | 流程骨架与执行矩阵 |
| `docs/framework/roles/` | 角色层 |
| `docs/framework/templates/` | 模板层 |
| `docs/framework/domains/` | 四份角色工程规范 |
| `docs/framework/rules/` | 通用工作规则 |
| `docs/framework/archive/` | 历史层 |
| `LICENSE` | MIT 许可 |

## 怎么用

1. 先读 `docs/framework/FRAMEWORK-FLOW.md`，确认三阶段、八个角色与执行矩阵；文件位置与固定产物路径见 `docs/framework/ARTIFACTS.md`。
2. 按 `docs/framework/README.md` 的目录表找到角色文件、模板与角色工程规范。
3. 在接入仓建立 `specs/changes/<CHG-ID>/`，照模板写需求文档与变更 spec，按三阶段推进。

## 与 v2.5 的关系

v3.0.0 以固定框架流程重建，核心内容分在 `docs/framework/` 下的五份文件里：`FRAMEWORK-FLOW.md` 管流程骨架与执行矩阵，`ARTIFACTS.md` 管文件与产物规则，`LONG-TERM-SPEC.md` 管长期 spec，`CONCEPTS.md` 管名词，`TASK-STATUS.md` 管任务与状态。v2.5 的规则册、任务矩阵、角色索引、附录、自检脚本与历史材料已归档到 `docs/framework/archive/`，保留原文件名，只读；现行流程不引用其中条目，查旧材料按归档原文读。
