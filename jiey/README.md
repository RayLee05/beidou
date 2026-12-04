# jiey 组内签核数据镜像（util80 最终版）

服务器源目录：

```text
/temp2/proj/yj/beidou/post/final          → 报告与图索引（symlink 到 util80 delivery）
/temp2/proj/yj/beidou/post/experiments/util80_20261127/
```

## 本目录结构

| 路径 | 内容 | 是否提交 Git |
| --- | --- | --- |
| `metadata/` | 汇总 JSON、STA 摘要 MD、GLS/GDS 校验 | **是**（小文件） |
| `figures/` | Floorplan～Route 截图 | **是** |
| `sta/` | `summary.json`、覆盖率表头、check/violations、`sta/logs/input_integrity.log` | **是**（不含 20MB `coverage.rpt` 全文） |
| `gls/logs/` | `compile.log`, `sdf.log`, `sim.log`, `input_integrity.log` | **是** |
| `large/` | GDS、SPEF、postroute 网表、完整 STA 报告 | **否**（`.gitignore`，本机用脚本拉取） |

**不单独建仓的原因：** 签核大包约 **GDS 492MB + SPEF ~900MB + 网表 ~54MB**，超过 GitHub 单文件 100MB 限制；与主工程同仓便于报告引用路径，大文件只在本机/集群保留。

## 拉取大文件（Git Bash / WSL）

```bash
cd jiey
bash sync_from_cluster.sh          # 默认：large/ 下 GDS + SPEF + postroute.v + 双角 coverage.rpt
bash sync_from_cluster.sh --meta-only   # 只更新 metadata/figures/sta 小文件
```

Windows PowerShell 可先装 OpenSSH/scp，或在 WSL 里执行上述命令。

## 与本账号工程的关系

- **RTL/综合** 同源 `bds_bb_6ch_pad_top`。
- **物理签核** 采用 util80 **route** 结果（STA/GDS/后仿）；本账号 ICC 完成至 **cts**（`physical_design/checkpoints/bds_6ch.mw`）。
- 实验报告引用：`deliverables/模块实验报告/05_版图设计与签核实验报告.md`、`验收签核/sta/`。

## 集群只读查看

```bash
cd /temp2/proj/yj/beidou/post/final
ls reports/sta reports/gls bds_bb_6ch_pad_top.gds
```