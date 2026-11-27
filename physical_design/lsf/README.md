# LSF 集群全芯片 ICC 流程（`vnc.buptic.top`）

BUPT 实验室 LSF + **ICC O-2018.06-SP5**，工程根目录示例：`/temp2/proj/zyf/beidou/physical_design`。

## 阶段脚本

| 脚本 | 阶段 |
| --- | --- |
| `setup_workspace.py` | Milkyway/TLU+/输入 |
| `00b_strip_del250_dc.tcl` | DC 去 DEL250 |
| `01_init.tcl` … `08_gds_export.tcl` | init → GDS |
| `run_sta.tcl` / `clean_postroute_sdc.py` | PrimeTime |

## 提交方式

```bash
# 非交互（推荐）
bash scripts/submit_icc_stage.sh place 03_place.tcl 16 131072

# 交互
bash scripts/run_icc_stage.sh place 03_place.tcl 16 131072
```

本机同步：`sync_scripts_to_server.sh`（Git Bash / WSL）。

## 路线说明

- 综合后 **DC  strip DEL250**，再 ICC（非 298 万单元膨胀网表）。
- Route 默认 **`route_opt -effort medium`**（见 `05_route.tcl`）；high 全芯片可 >3 天且无检查点。
- 进度与集群作业 ID：`deliverables/模块实验报告/05_版图设计与签核进度_20261120.md`

不入库：Milkyway 检查点、SPEF、集群 `logs/` 全量。