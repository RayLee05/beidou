# 本机迁移与续跑

2026-11-16 已下载的迁移包位于：

- Windows：`D:\A_workfiles\dbe\beidou_migration_20261116`
- 原共享挂载可用时的 Linux 路径：`/home/IC/dbe/beidou_migration_20261116`
- VM：`E:\BaiduNetdiskDownload\617\EDA.vmx`；连接脚本：`D:\A_workfiles\dbe\vm\Connect-DbeVm.ps1`

先读迁移包中的 `先读我.md`。三个压缩包合计约 2.39 GB，下载分块、完整包和最终网表均已校验；清单见 [download_verified_20261116.json](download_verified_20261116.json)。
本目录保存操作脚本副本，完整压缩包只在本地。GitHub 代码后续更新不会改写已校验压缩包；复现原结果时以压缩包内作业源快照为准。

## 先确认本机环境

Windows PowerShell：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File D:\A_workfiles\dbe\vm\Connect-DbeVm.ps1 -Check
```

该入口在 dbe 项目中，已关机时可按其手册使用 `-Start`。本次迁移期间 VM 已启动，但检查未获得可用 IPv4/SSH；本机工具和许可证尚未实时验证。
连接恢复、共享目录挂载后，在 Linux 已加载 EDA 环境的终端运行：

```bash
bash /home/IC/dbe/beidou_migration_20261116/check_environment.sh
```

当前 VM 配置 4 vCPU、8 GB RAM，宿主机约 16 GB RAM。实验室完整 Floorplan 前置检查的峰值约 8.03 GiB RSS，不能保证该 VM 能完成后续布局。
先核实可用内存/swap 和工具许可；资源不足时保留检查点再迁移或调整实现方式。

## 在 Linux 原生磁盘解包

Milkyway/PDK 中有 `CELL:1` 等文件名。**不要在 Windows、NTFS 或 VMware 共享盘内直接解包。**

```bash
bash /home/IC/dbe/beidou_migration_20261116/unpack_linux.sh "$HOME/beidou_local_20261116"
```

脚本先检查 `archives/SHA256SUMS`，再解包到 `pdk/tsmc28`、`checkpoint/work.mw`、`project`，并验证最终网表。
若已有同名工作库则停止，使用新的目标目录。预留至少约 15 GB 解包空间，后续作业需要额外空间。

## ICC 与 Innovus 路线

本机有兼容 ICC 和可用许可证时：

```bash
bash -lc 'command -v icc_shell'
bash /home/IC/dbe/beidou_migration_20261116/resume_icc.sh "$HOME/beidou_local_20261116"
```

入口复制独立工作库、设置 `PD_PDK_ROOT`、执行 `set_mw_lib_reference`，从 `floorplan_initialized` 尝试初始布局。
日志及报告回传到迁移包的 `local_runs/`；完整数据库留在 Linux 原生磁盘的 `runs/`。
入口已通过 Bash 语法检查，尚未在本机完成完整设计的工具/许可及布局验证。

原 dbe 说明记录的是 Innovus 20.10、TSMC40 工程及 2 CPU fexl 许可，不能直接作为本次 ICC/TSMC28 的配置。
若本机只有 Innovus，需要用北斗的 Verilog/SDC、对应 LEF/Liberty 和匹配 RC 重新建工程，不能续读 Milkyway。
实验室 TSMC28 目录中尚未找到匹配的 Cadence technology LEF、QRC techfile 或 cap table，需要补齐/确认后再导入。

## 文件边界

工艺包含实验室完整 TSMC28 目录中的现有物理/时序/模型/验证文件，尚未逐一验证所有后期签核配套。
此次没有复制 EDA 软件安装目录和许可证，没有取回队友集群上的 DDC/SDF/VCD/SAIF，也没有尚未生成的布线后 GDS/SDF/寄生文件。
阶段结果、未关闭问题和后续计划见 [交接记录](../../docs/PHYSICAL_DESIGN_STATUS_20261116.md)。
