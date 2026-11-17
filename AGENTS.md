# 项目级 Agent 工作约定

本仓库使用项目治理控制面。机器可读治理对象是项目事实入口，本文件只提供工作协议，不重复业务规则。

规范：`governanceStandard` v0.1.1，规范根 `governance/`（子目录，`--mode existing`）。治理骨架已接入，onboarding 尚未完成；下一步是「存量系统发现」。不要从代码自动批准 L0。

## 权威入口

- 治理清单：`governance/architecture/governance.json`
- 语义地图：`governance/architecture/traceability/semantic-map.json`
- 架构合同：`governance/architecture/contracts/`
- Inventory：`governance/architecture/inventories/`
- 工作包：`governance/architecture/work-packages/`
- 证据：`governance/architecture/evidence/`

## 开发前准入

任何可能改变业务语义、权限、生命周期、数据归属、跨模块写入、Agent 上下文或持久化执行的任务，都必须声明以下结论之一：

1. 不影响 L0；
2. 修改已有 L0；
3. 新增 L0。

影响 L0 时，必须先明确阶段、角色、业务对象、不变量、禁止结果、L1 责任、L2 组件和所需证据。没有已批准工作包时不得实现。

## 实现协议

- 只修改任务信封与工作包声明的范围；
- 发现实际影响超出声明时，立即停止扩展并重新准入；
- 不得绕过统一授权、状态迁移、权威写入和审计边界；
- 不得用兼容分支隐藏业务语义冲突；
- 不得把已委派实现等同于已完成架构审查。

## 验收协议

- 比较声明影响和实际影响；
- 检查未映射的相关路径；
- 区分静态扫描、契约测试、单元/集成测试和运行态 E2E；
- 证据必须绑定不可变 commit；
- 缺少、失败或跳过的证据必须明确报告。

## 常用任务入口

快捷任务是操作剧本，不是权威事实。与任务信封冲突时以信封为准并停止。

- 治理类：`governance/.ai/tasks/govTasks/`（建立候选语义、存量系统发现、架构准入、受治理实现、架构审查、证据收口、治理结构审计）
- 工程类：`governance/.ai/tasks/projectTasks/`（提交到 git、远程信息、推送、拉取、创建分支、新增快捷任务）

## 常用命令

```text
python3 governance/architecture/tools/audit_project.py
```

不传 `--target` 时审计本仓库。`--target` 只能是项目根或 `governance/`。脚本核对治理结构、根目录 `AGENTS.md`，以及已冻结基线是否在本仓库中。它不检查产品行为，也不评价运行态证据。
