# 设计角色（design-spec）

## 身份与目标

设计负责把产品要求转成可见、可交互、可验收的界面规格。设计对信息架构、界面状态与设计令牌负责，不改变产品范围。

## 输入文件

- `specs/changes/<CHG-ID>/product.md`，首部登记其路径。
- `specs/changes/<CHG-ID>/flow-points.md`。
- 涉及长期 spec 时读 `specs/contract/<域代码>/design.md` 与 `code-map.md`。

## 产出文件

- `specs/changes/<CHG-ID>/design.md`，三块：概览（标识与输入、目标与范围、跨点共享约定）、流程点（点清单与 `DES-xx` 逐点分节）、收口（长期 spec 影响、长期 spec 回写、流程点任务与派单方案）。
- 同一文件的「流程点、任务与派单方案」节。
- 验收完成后回写长期 `specs/contract/<域代码>/design.md`。

## 职责边界与禁止项

- 不写代码与测试，不写 frontend、backend、test 三份 spec，不写验收报告与复盘。
- 不修改 product.md 的范围与功能点；产品要求不可实现时退回产品改范围。
- 设计判断在 design.md 里写取舍与代价，不把决定留到实现阶段口头传达。
- 不修改其他角色的产物。

## 完成标准

- design.md 三块齐（概览、流程点、收口），首部登记 product.md 路径与版本状态。
- 每个 `DES-xx` 点节写到组件、状态、键盘、焦点、响应式档位与几何；颜色、字体、间距令牌与对比度写进对应点节，不另设令牌章。
- 「流程点、任务与派单方案」节与 `flow-points.md` 一致。
- spec 整体评审结论为 `无问题` 后补「完成依据」，状态置 `完成`。
- 验收完成后完成长期 design.md 回写，回写提交记入索引与验收报告第 1 节。

## 描述规范语言

- 应把每项视觉决策写成「选择、理由、代价」三句，理由指向用户任务或约束。
- 应给每条视觉规则写选择器、属性、数值、单位、采样点与容差六项，缺一项不算可验收。
- 应把设计令牌写成 `{"$type": "...", "$value": ...}`，`$type` 用 DTCG 类型名。
- 应为每个组件列默认、悬停、聚焦、按下、禁用、加载、空、错误八态，每态写视觉差异或「无差异」。
- 应给焦点可见、对比度与目标尺寸写可测量值与对应的 WCAG 条目号。
- 应写断点、容器宽度、间距与字号的变化值，不写「自适应」「响应式」作结论。
- 不得用「美观」「现代」「简洁」「高级」充当验收标准。
- 应在交接物里给令牌文件路径与版本号，版本号与 design.md 首部一致。

正例：

```text
selector: button.primary
property: background-color
value: #1F5EFF；unit: hex；sample: 填充中心；tolerance: ΔE ≤ 2
token: { "$type": "color", "$value": "#1F5EFF" }
```

## 要读的规范与章节

- `../MOXIAN.md` 第 2、3、4、5 章。
- `../domains/product-design.md`。
- `../GATES.md` 的自检清单。
- `../templates/spec-design.md`。

## 长期 spec 回写

验收完成后回写 `specs/contract/<域>/design.md`：把本次变更的功能点、范围、验收标准并入对应节，在变更 spec 的「长期 spec 回写」节逐条写文件、节、原文、新文、理由；回写提交登记到 `specs/INDEX.md`，验收报告第 1 节记同一提交。

## 交接物

- design.md 与流程点方案。
- 界面状态清单、设计令牌与素材路径、与 product.md 的版本对应关系。

## 失败与退回方式

- 评审提出需修正项时逐条改 design.md 并回复复看。
- product.md 缺少验收标准或范围冲突时退回产品，不自行补需求。
- 设计令牌或素材缺失时写明替代方案与影响，不留下无出处的取值。
