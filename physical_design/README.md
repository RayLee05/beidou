# 六通道物理实现脚本

当前进度（2026-11）：**LSF 集群**上已完成 init / floorplan / place / CTS；Route 多次尝试后暂停，检查点 **`cts:1`** 可用。详见 [版图签核进度](../deliverables/模块实验报告/05_版图设计与签核进度_20261120.md)。**集群脚本**见 [physical_design/lsf](lsf/README.md)。

历史 **vm-ic** 方案与 `floorplan_initialized` 见 [进展与计划](../docs/PHYSICAL_DESIGN_STATUS_20261116.md)。

输入基线为 `de81419`，真实 PAD 顶层 `bds_bb_6ch_pad_top`。脚本沿用最终综合网表及约束，不改变通道数和算法参数。
实验室工具为 ICC L-2016.03-SP1（64 位）、4 CPU、约 10 GiB RAM。远程入口使用 SSH 别名 `vm-ic`，强制校验主机密钥；SSH 密钥与配置由本机提供。

## 阶段与适用范围

| 脚本阶段 | 用途 | 已执行范围 |
| --- | --- | --- |
| `audit_library` | 对照模型、Milkyway、LEF 核对 97 种单元的引脚/面积/层映射 | 小电路工作库加载所需参考单元；不替代 Library Compiler 检查 |
| `probe_floorplan` | 用 4 PAD + 1 触发器验证 PAD/供电/Floorplan 的原生命令 | 小电路通过 |
| `audit_connectivity` | 精确选择 6330 个无驱动网，沿全部逻辑弧追踪时序终点；不编辑网表 | 完整六通道复核通过，终点扇出为 0 |
| `prepare_floorplan` | 建立约 3800 µm 方形核心、30 µm I/O 间距及 PAD/供电逻辑连接 | 完整设计已保存检查点；电源 PAD 数量仍需封装/ESD/电源评估 |
| `probe_placement` | 共用布局流程的冒烟检查 | 仅小电路通过 |
| `initial_placement` | 初始布局、合法化和阶段检查 | 完整设计尚未执行 |

## 远程实验室入口

从仓库根目录执行，需本机 Python 3.12+、Git、OpenSSH、已验证的 `vm-ic` 连接，以及远端已有的基础 Milkyway 作业。
远程脚本不会从空目录建立综合输入；原始导入检查点或本地迁移包需另行具备。

```powershell
python physical_design/scripts/remote.py submit --job UNIQUE_NAME --stage prepare_floorplan --base-job icc-full-import-20261116-v2
python physical_design/scripts/remote.py status --job UNIQUE_NAME
python physical_design/scripts/remote.py fetch --job UNIQUE_NAME
```

完整 Floorplan 后续若在实验室继续，可将 `--stage initial_placement --base-job pd-floorplan-20261116-v1 --base-cell floorplan_initialized` 传给提交入口。
当前按用户要求优先迁移本机，尚未提交该完整布局作业。

`remote.py` 为每个作业上传源代码快照、保存 SHA256，并复制独立 Milkyway 工作库；不修改共享 PDK。
单次作业限制 1 小时，并在可回收内存低于约 1 GiB 时发送终止信号。此保护不保证所有布局规模都能放入现有内存。
只对已记录退出码的作业取回结果。`exit_code=0` 只表明该脚本和错误扫描完成，不能替代各阶段验收。

`config/required_references.json` 和 `config/undriven_nets.json` 固定对应 `de81419`，后者含原始报告哈希。
更换网表时应重做覆盖及连通性清单，不能把旧清单的审查结论沿用为新设计通过。
这些配置已纳入仓库，远程提交器不再依赖本机 `.scratch` 或未上传的原始报告。

## 本机迁移与仓库范围

完整迁移包位于 `D:\A_workfiles\dbe\beidou_migration_20261116`，操作步骤、校验值与入口脚本见 [migration](migration/README.md)。
`library_setup.tcl` 默认使用实验室工艺路径，也支持环境变量 `PD_PDK_ROOT`。本机入口会重映射工作库的三份 Milkyway 参考路径。
本次 GitHub 脚本含迁移及配置外置改动；实测数据对应归档作业的固定源快照，源文件哈希记录在 [证据摘要](../版图设计/证据摘要_20261116.json)。

GitHub 保存自编脚本、输入约束、示意图、配置和证据摘要。原始日志留在本地，PDK、TF、DB、TLU+、Milkyway、GDS/DEF 和完整迁移压缩包不入库。
