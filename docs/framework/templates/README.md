# 框架模板目录

版本：模板层 v3，2026-12-10。状态：active。现行模板 42 份，加本索引共 43 个文件；历史件 30 份不计入现行计数，其中 `archive/` 4 份只读保留，`docs/framework/archive/templates-v2.5/` 14 份、`docs/framework/archive/templates-v2.5/long-term-v3/` 6 份与 `docs/framework/archive/templates-v2.5/artifacts-v3/` 6 份为旧流程、旧长期 spec 与旧文档模板归档。框架版本见 `docs/framework/VERSION`。

## 1 使用约定

模板只固定章节名与顺序、必填项与首部字段，不限制句子写法。复制到目标路径后，把 `<...>` 换成真实内容，删掉填写说明与占位行；章节名与顺序不自行增删，确需新增时先改 `docs/framework/ARTIFACTS.md` 或 `docs/framework/LONG-TERM-SPEC.md` 的对应固定骨架。模板正文不含示例项目内容，所有待填位置都写成 `<...>` 占位。

变更 spec 与长期 spec 的首部字段与章节骨架分别见 `docs/framework/ARTIFACTS.md` 的「变更 spec 格式与模板」一节与 `docs/framework/LONG-TERM-SPEC.md`。模板里出现的目标路径按 `docs/framework/ARTIFACTS.md` 的「文件管理规范」与「全部文档清单」执行，不另建存放目录。

## 2 五目录索引

| 目录 | 份数 | 用途 | 何时用 |
|---|---:|---|---|
| `change/` | 6 | 本次变更的产品、设计、架构、测试 spec 模板 | 阶段一写变更 spec 时，按涉及的角色复制到 `specs/changes/<CHG-ID>/` |
| `long-term/` | 9 | 五棵角色树的长期 spec 模板 | 建树时按模板首部写的目标路径复制到 `specs/contract/` 下；阶段三回写时在原文件上改，不重新抄模板 |
| `artifacts/` | 2 | 全部文档清单里需要骨架的文书模板 | 需求文档按变更写，进度表由项目经理在留痕或交接时整份覆盖写（任务内容、开发详情、负责人、当前状态、开始时间、完成时间） |
| `engineering/` | 23 | 工程与条件附件的素材模板 | 变更触发对应工程条件时才用，不随每次变更产生 |
| `workspace/` | 2 | 工作区收口文书模板 | 项目复盘与长期技术债清单维护时使用，按工作区规则执行 |

engineering 与 workspace 是条件附件，不属于固定产物，任务确需时按附件使用，不计入文档总数，也不视为新增流程文档；口径见 `docs/framework/ARTIFACTS.md` 的「文件管理规范」。

## 3 变更 spec 与长期 spec 模板

变更 spec 模板 6 份，文件名与目标文件同名：

| 模板 | 目标路径 |
|---|---|
| `change/product.md` | `specs/changes/<CHG-ID>/product.md` |
| `change/design.md` | `specs/changes/<CHG-ID>/design.md` |
| `change/tech.md` | `specs/changes/<CHG-ID>/tech.md` |
| `change/frontend.md` | `specs/changes/<CHG-ID>/frontend.md` |
| `change/backend.md` | `specs/changes/<CHG-ID>/backend.md` |
| `change/test.md` | `specs/changes/<CHG-ID>/test.md` |

长期 spec 模板 9 份，按五棵角色树组织：顶层索引 1 份、角色索引 1 份、分类索引 1 份、角色功能点文件 5 份、主题文件 1 份。功能点在顶层注册表登记一次，五棵树引用同一编号；简单功能点内联在分类 `INDEX.md`，复杂功能点拆成 `FP-` 文件。

| 模板 | 目标路径 |
|---|---|
| `long-term/INDEX-top.md` | `specs/contract/INDEX.md` |
| `long-term/INDEX-role.md` | `specs/contract/<角色>/INDEX.md` |
| `long-term/INDEX-category.md` | `specs/contract/<角色>/<分类代码>-<分类名称>/INDEX.md`，可继续下分层级 |
| `long-term/FP-product.md` | `specs/contract/product/<分类路径>/FP-<分类代码>-<三位序号>.md` |
| `long-term/FP-design.md` | `specs/contract/design/<分类路径>/FP-<分类代码>-<三位序号>.md` |
| `long-term/FP-frontend.md` | `specs/contract/frontend/<分类路径>/FP-<分类代码>-<三位序号>.md` |
| `long-term/FP-backend.md` | `specs/contract/backend/<分类路径>/FP-<分类代码>-<三位序号>.md` |
| `long-term/FP-test.md` | `specs/contract/test/<分类路径>/FP-<分类代码>-<三位序号>.md` |
| `long-term/topic.md` | `specs/contract/<角色>/<分类路径>/<主题名称>.md` |

长期 spec 没有 `tech.md`。技术性长期内容写在前端、后端角色树，跨前后端的约定在两棵树里各写一条并互相注明；顶层注册表只登记编号、名称、分类与覆盖状态，不写设计内容。

## 4 固定产物模板

| 模板 | 目标路径或模式 | 产出角色 |
|---|---|---|
| `artifacts/requirement.md` | `specs/changes/<CHG-ID>/requirement.md` | 需求方 |
| `artifacts/STATUS.md` | `specs/changes/<CHG-ID>/STATUS.md` | 项目经理 |

任务索引、评审、验收、端到端测试与回写验收不再建文件。产品、设计、测试不拆任务；开发任务由架构在 `frontend.md`、`backend.md` 的「流程点与任务拆分分配」一节拆分并给出任务 ID，单一改动可以不拆；任务与状态由项目经理在上下文用进度表维护，只在留痕或交接时整份覆盖写入 `STATUS.md`。评审回执、验收回执、测试回执与回写验收回执走消息，回执固定三行，第一行写结论，第二行写证据路径，第三行写下一步。

## 5 工程附件与工作区文书

`engineering/` 的 23 份按工程条件使用，变更触发对应条件时复制到 `specs/changes/<CHG-ID>/` 作为附件，不计入全部文档清单：`a11y-checklist.md`、`adr.md`、`audit-events.md`、`cli-contract.md`、`cli-release-checklist.md`、`compliance-disposal-record.md`、`dependency-upgrade.md`、`drill-report.md`、`external-dependency.md`、`gray-release.md`、`localization-checklist.md`、`migration-plan.md`、`offline-sync.md`、`permission-policy-matrix.md`、`release-signing-checklist.md`、`repro.md`、`runbook.md`、`security-matrix.md`、`sharding-plan.md`、`slo.md`、`tenant-isolation-checklist.md`、`token-change.md`、`visual-baseline.md`。

| 模板 | 用途 | 目标路径 |
|---|---|---|
| `workspace/RETRO.md` | 复盘，不超过 40 行，由产品写 | `docs/plan/RETRO-<YYYYMMDD>-<REQ-ID>.md` |
| `workspace/TECH-DEBT.md` | 长期技术债清单，编号 `DEBT-<NNN>` | `docs/plan/TECH-DEBT.md` |

## 6 旧模板到现行文档的对照

| 旧模板 | 旧用途 | 现在的落点 |
|---|---|---|
| `spec-product.md` | 产品视角变更 spec | `change/product.md`，旧件已归档 |
| `spec-design.md` | 设计 spec | `change/design.md`，旧件已归档 |
| `spec-tech.md` | 技术视角变更 spec | `change/tech.md`，旧件已归档 |
| `spec-frontend.md` | 前端 spec | `change/frontend.md`，旧件已归档 |
| `spec-backend.md` | 后端 spec | `change/backend.md`，旧件已归档 |
| `spec-test.md` | 测试 spec | `change/test.md`，旧件已归档 |
| `product.md`、`design.md`、`frontend.md`、`backend.md`、`test.md`、`code-map.md`（原 `long-term/`） | 按能力分类建目录、每个目录一套同名文件的长期 spec | 改为五棵角色树的 9 份模板，旧件归档到 `docs/framework/archive/templates-v2.5/long-term-v3/` |
| `accept.md` | 四节验收报告 | 验收不再写报告文件：结论写验收回执的结论行，证据写证据行；原 `artifacts/ACCEPT.md` 已归档到 `docs/framework/archive/templates-v2.5/artifacts-v3/` |
| `change.md` | 变更包总表与状态流转 | 内容拆到 `artifacts/requirement.md`、6 份 `change/` spec、项目经理上下文里的进度表，以及评审回执与验收回执 |
| `contract-table.md` | 五列契约表与冻结流程 | 接口与错误契约写进 `change/tech.md`，长期契约索引写进后端角色树的功能点文件（`long-term/FP-backend.md`） |
| `evidence-index.md` | 证据登记表 | 证据路径写法并入回执第二行与验收标准 |
| `task-card.md` | 派单卡 | 派单信息并入回执消息与项目经理上下文里的进度表，开发任务拆分写进前端、后端变更 spec |
| `component-spec.md` | 组件 spec | 组件与状态写进 `change/design.md` |
| `defect-record.md` | 缺陷记录 | 复现记录随验收回执的证据行引用 |
| `fp-coverage.md` | 功能点覆盖表 | 覆盖关系写进 `change/product.md` 与 `change/test.md` |
| `RETRO.md` | 复盘 | `workspace/RETRO.md` |
| `TECH-DEBT.md` | 技术债清单 | `workspace/TECH-DEBT.md` |
| 23 份工程附件 | 条件附件 | `engineering/`，改为条件附件 |
| `TASKS.md`、`SPEC-REVIEW.md`、`E2E.md`、`ACCEPT.md`、`ACCEPT-WRITEBACK.md`（本次归档） | 任务索引、评审、端到端与验收报告模板 | 不再产出文件：任务与状态由项目经理在上下文用进度表维护，只在留痕或交接时整份覆盖写入 `artifacts/STATUS.md`，评审、测试与验收结论走回执消息；旧件归档到 `docs/framework/archive/templates-v2.5/artifacts-v3/` |
| `README.md` | 旧模板索引 | 由本文件取代 |

## 7 归档

`archive/` 的 4 份只读保留，不参与现行计数，也不接入任何流程：`accept.md`（v2.0 七节验收模板）、`delivery.md`（七节交付报告）、`review.md`（v2.0 评审记录）、`README.md`（归档目录索引）。评审记录的四节骨架已改为评审回执，旧件只作对照。

旧流程模板 14 份整体移到 `docs/framework/archive/templates-v2.5/`，字节未改：6 份 `spec-*.md`、`change.md`、`contract-table.md`、`evidence-index.md`、`task-card.md`、`component-spec.md`、`defect-record.md`、`fp-coverage.md`、`accept.md`。归档件只作历史对照，不改引用，也不再作为现行模板的输入。

原长期 spec 模板 6 份移到 `docs/framework/archive/templates-v2.5/long-term-v3/`，字节未改：五份同名 spec 加一份旧代码地图模板。这 6 份只作历史对照，不再作为现行模板的输入。

旧文档模板 6 份移到 `docs/framework/archive/templates-v2.5/artifacts-v3/`，字节未改：`TASKS.md`、`SPEC-REVIEW.md`、`E2E.md`、`ACCEPT.md`、`ACCEPT-WRITEBACK.md`、`task.md`。这 6 份只作历史对照，不再作为现行模板的输入；任务与状态改由项目经理在上下文用进度表维护，评审、测试与验收结论走回执消息。

## 8 计数口径

现行 42 份为 `change/` 6 份、`long-term/` 9 份、`artifacts/` 2 份、`engineering/` 23 份、`workspace/` 2 份，加本索引共 43 个文件。历史件 30 份不计入：`archive/` 4 份、`docs/framework/archive/templates-v2.5/` 14 份、`docs/framework/archive/templates-v2.5/long-term-v3/` 6 份与 `docs/framework/archive/templates-v2.5/artifacts-v3/` 6 份。
