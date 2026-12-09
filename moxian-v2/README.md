# 墨线框架 v3.0.0

墨线是一套面向单机、多智能体协作的规格驱动开发框架，用中文文档固定从需求到交付的流程骨架、八个角色的分工与产物路径。它不绑定某个产品或代码仓，接入方在自己的仓里按 `specs/changes/`、`specs/contract/` 与 `docs/testing/` 放置产物，按本仓给出的骨架推进。

当前版本 `v3.0.0`，版本号以根目录 `VERSION` 与 `docs/framework/VERSION` 两处为准，正文与变更记录中的版本字样只作展示。远端为 `git@github.com:YJM1024/moxian-framework.git`，页面 <https://github.com/YJM1024/moxian-framework>，分支 `main`。

## 结构

框架按金字塔组织，上层定骨架，下层补细节。

| 层 | 位置 | 内容 |
|---|---|---|
| 核心 | `docs/framework/FRAMEWORK-FLOW.md` | 三阶段流程、八角色、产物清单与执行矩阵，唯一核心 |
| 角色 | `docs/framework/roles/` | 八个角色共 16 份文件 |
| 模板 | `docs/framework/templates/` | `change/`、`long-term/`、`artifacts/` 三套流程模板 |
| 细则 | `docs/framework/domains/`、`docs/framework/rules/`、`docs/framework/templates/engineering/` | 四个能力域的工程要求、投入档位与工程模板 |
| 历史 | `docs/framework/archive/` | v2.5 及更早材料，只读 |

## 目录入口

| 路径 | 用途 |
|---|---|
| `README.md` | 本页，仓库入口 |
| `CHANGELOG.md` | 版本变更记录 |
| `VERSION` | 当前版本号，一行 |
| `docs/framework/README.md` | 框架入口，分层、目录与维护规则 |
| `docs/framework/FRAMEWORK-FLOW.md` | 流程核心 |
| `docs/framework/roles/` | 角色层 |
| `docs/framework/templates/` | 模板层 |
| `docs/framework/domains/` | 四个能力域的工程要求 |
| `docs/framework/rules/` | 通用工作规则 |
| `docs/framework/archive/` | 历史层 |
| `LICENSE` | MIT 许可 |

## 怎么用

1. 先读 `docs/framework/FRAMEWORK-FLOW.md`，确认三阶段、八个角色与固定产物路径。
2. 按 `docs/framework/README.md` 的目录表找到角色文件、模板与域规范。
3. 在接入仓建立 `specs/changes/<CHG-ID>/`，照模板写 spec、任务与验收报告，按三阶段推进。

## 与 v2.5 的关系

v3.0.0 以固定框架流程重建，`docs/framework/FRAMEWORK-FLOW.md` 成为唯一核心。v2.5 的规则册、任务矩阵、角色索引、附录、自检脚本与历史材料已归档到 `docs/framework/archive/`，保留原文件名，只读；现行流程不引用其中条目，查旧材料按归档原文读。
