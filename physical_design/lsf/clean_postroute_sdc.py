#!/usr/bin/env python3
"""Prepare clean post-route SDC for PrimeTime (removes ICC lumped net RC and bc_wc operating conditions)."""

from pathlib import Path
import hashlib
import json

PD_ROOT = Path("/temp2/proj/zyf/beidou/physical_design")
RAW_SDC = PD_ROOT / "results/bds_bb_6ch_pad_top_postroute_raw.sdc"
CLEAN_SDC = PD_ROOT / "results/bds_bb_6ch_pad_top_postroute.sdc"
STA_INPUT = PD_ROOT / "sta/input"
STA_LIBS = PD_ROOT / "sta/libs"
LIB_ROOT = Path("/temp2/proj/yj/beidou/syn/lib/tsmc28")


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(8 * 1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    if not RAW_SDC.is_file():
        raise FileNotFoundError(str(RAW_SDC))

    removed_counts = {
        "lumped_net_load": 0,
        "lumped_net_resistance": 0,
        "operating_conditions": 0,
        "wire_load": 0,
        "ideal_or_clock_transition": 0,
    }
    kept_lines = []
    for line in RAW_SDC.read_text(encoding="utf-8", errors="ignore").splitlines():
        s = line.strip()
        if s.startswith("set_load ") and "[get_nets" in s:
            removed_counts["lumped_net_load"] += 1
        elif s.startswith("set_resistance ") and "[get_nets" in s:
            removed_counts["lumped_net_resistance"] += 1
        elif s.startswith("set_operating_conditions "):
            removed_counts["operating_conditions"] += 1
        elif s.startswith(("set_wire_load_model ", "set_wire_load_mode ")):
            removed_counts["wire_load"] += 1
        elif s.startswith(("set_ideal_network ", "set_clock_transition ")):
            removed_counts["ideal_or_clock_transition"] += 1
        else:
            kept_lines.append(line)

    CLEAN_SDC.write_text("\n".join(kept_lines) + "\n", encoding="utf-8")

    # Populate sta/input and sta/libs symlinks per PrimeTime manual layout
    STA_INPUT.mkdir(parents=True, exist_ok=True)
    STA_LIBS.mkdir(parents=True, exist_ok=True)

    links = {
        STA_INPUT / "bds_bb_6ch_pad_top_postroute.v": PD_ROOT / "results/bds_bb_6ch_pad_top_postroute.v",
        STA_INPUT / "bds_bb_6ch_pad_top.sdc": CLEAN_SDC,
        STA_INPUT / "bds_bb_6ch_pad_top_rcworst.spef": PD_ROOT / "results/bds_bb_6ch_pad_top.max",
        STA_INPUT / "bds_bb_6ch_pad_top_rcbest.spef": PD_ROOT / "results/bds_bb_6ch_pad_top.min",
        STA_LIBS / "tcbn28hpcplusbwp40p140ssg0p81v125c.db": LIB_ROOT / "logic/selected_db/tcbn28hpcplusbwp40p140ssg0p81v125c.db",
        STA_LIBS / "tcbn28hpcplusbwp40p140ffg0p99vm40c.db": LIB_ROOT / "logic/selected_db/tcbn28hpcplusbwp40p140ffg0p99vm40c.db",
        STA_LIBS / "tphn28hpcpgv18ssg0p81v1p62v125c.db": LIB_ROOT / "pad/timing_nldm/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a/tphn28hpcpgv18ssg0p81v1p62v125c.db",
        STA_LIBS / "tphn28hpcpgv18ffg0p99v1p98vm40c.db": LIB_ROOT / "pad/timing_nldm/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a/tphn28hpcpgv18ffg0p99v1p98vm40c.db",
    }
    for dst, src in links.items():
        if dst.exists() or dst.is_symlink():
            dst.unlink()
        dst.symlink_to(src)

    meta = {
        "raw_sdc": str(RAW_SDC),
        "clean_sdc": str(CLEAN_SDC),
        "raw_sha256": sha256_file(RAW_SDC),
        "clean_sha256": sha256_file(CLEAN_SDC),
        "removed_counts": removed_counts,
    }
    (PD_ROOT / "reports/extracted/sdc_cleanup.json").write_text(json.dumps(meta, indent=2) + "\n")
    print(json.dumps(meta, indent=2))


if __name__ == "__main__":
    main()
