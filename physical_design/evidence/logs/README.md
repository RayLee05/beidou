# ICC / STA 运行日志（集群镜像）

源目录：`/temp2/proj/zyf/beidou/physical_design/logs/`

本目录由 `lsf/sync_logs_from_cluster.sh` 同步。超大文件不入库全文：

| 集群文件 | 本仓文件 | 说明 |
| --- | --- | --- |
| `00b_strip_del250_dc.log` (~108MB) | `00b_strip_del250_dc_excerpt.log` | grep 摘要 + tail |
| `route.log` / `route_low_aborted_*.log` (~180MB) | `route_low_aborted_*_tail4000.log`, `route_progress_grep.log` | 中止诊断用尾部与关键字 |

完整日志仅在集群保留；更新镜像：

```bash
cd physical_design/lsf && bash sync_logs_from_cluster.sh
```