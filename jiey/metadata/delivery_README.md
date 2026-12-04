# 最终交付：80%核心利用率版本

Word报告共15页，第9节比较原版46.3520%、约70%和约80%三种方案的阶段面积、时序、时钟树、拥塞及最终验证。对比原始资料见reports/comparison。
先看下面三个入口：

| 内容 | 文件 / 操作 |
|---|---|
| 实验报告 | [打开润色版Word](北斗B1I六通道后端实验报告_80pct_润色版.docx)；[结果汇总](最终结果汇总.md) |
| 最终版图 | 在服务器VNC终端运行下方命令；六阶段原生图在[figures/native](figures/native) |
| GDS | `bds_bb_6ch_pad_top.gds`，515,816,056字节，SHA256见manifest.json |

```bash
cd /temp2/proj/yj/beidou/post/experiments/util80_20261127/delivery
bash open_layout.sh route
```

同一脚本支持`init`、`floorplan`、`place`、`cts`、`route`、`extracted`；例如`bash open_layout.sh cts`。脚本内部通过`bsub -I`提交，同版本重复打开会复用查看器。脚本在服务器原工程环境中使用。

- [最终静态时序报告](reports/sta/最终静态时序报告.md)：两角汇总及原始setup、hold等报告。
- `reports/stages/`：各阶段面积、时序、约束与布局检查。
- `reports/physical/`：最终几何、开路、PG及版本绑定凭据。
- `reports/congestion/`：Place/CTS估计与最终Route详细拥塞报告。
- `reports/gls/`：本次原始反标、仿真、编译日志、条件hold视图审计和对照结果。
- `waveforms/keys.vcd`：完整原始波形，供自行查看。
- `figures/`：报告所用图和原生阶段截图。

资料包ZIP包含报告、截图、原始报告及VCD；GDS作为同目录独立文件提供。原版数据保留在服务器`/temp2/proj/yj/beidou/post`，本版本工程为`/temp2/proj/yj/beidou/post/experiments/util80_20261127`。
