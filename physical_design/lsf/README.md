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

- 综合后 **DC strip DEL250**，再 ICC（非 298 万单元膨胀网表）。
- **Route（借鉴 yj/post）**：`fanout_fix.tcl` → **`route_opt -effort medium`**（或 `export BDS_ROUTE_EFFORT=low`）→ `route_raw` → `route_hold_settle.tcl` → `route`。
- **不要用 high 单次全长 route_opt**（全芯片易多轮 DR Iter、数天无检查点）。
- `01_init.tcl` 已加载 **`apply_core_limits.tcl`**（max_transition/cap 与 SDC 对齐）。
- 进度：`deliverables/模块实验报告/05_版图设计与签核进度_20261120.md`

```bash
# 更保守、优先跑通
export BDS_ROUTE_EFFORT=low
bash scripts/submit_icc_stage.sh route 05_route.tcl 16 131072
```

不入库：Milkyway 检查点、SPEF、集群 `logs/` 全量。