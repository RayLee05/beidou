#!/usr/bin/env python3
"""Lossless binary GDSII merger: combines ICC routed top GDS with full vendor stdcell + IO GDS."""

from pathlib import Path
from fractions import Fraction
import hashlib
import json
import struct

PD_ROOT = Path("/temp2/proj/zyf/beidou/physical_design")
LIB_ROOT = Path("/temp2/proj/yj/beidou/syn/lib/tsmc28")
TOP_NAME = "bds_bb_6ch_pad_top"

ROUTING_GDS = PD_ROOT / "gds/top_routing_only.gds"
FINAL_GDS = PD_ROOT / "results/bds_bb_6ch_pad_top.gds"

VENDOR_GDS = {
    "stdcell_110a": LIB_ROOT / "verification/gds/extracted/TSMCHOME/digital/Back_End/gds/tcbn28hpcplusbwp40p140_110a/tcbn28hpcplusbwp40p140.gds",
    "io_110a_9lm": LIB_ROOT / "pad/verification_gds_9lm/TSMCHOME/digital/Back_End/gds/tphn28hpcpgv18_110a/mt_2/9lm/tphn28hpcpgv18.gds",
}


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def parse_real8(v: bytes) -> Fraction:
    if not any(v):
        return Fraction(0)
    sign = -1 if (v[0] & 0x80) else 1
    mant = int.from_bytes(v[1:], "big")
    exp = (v[0] & 0x7F) - 64
    return sign * Fraction(mant, 1 << 56) * (Fraction(16) ** exp)


def parse_gds(path: Path) -> dict:
    data = path.read_bytes()
    header_records = []
    cells = {}
    srefs = {}
    cur_start = None
    cur_name = None
    cur_srefs = set()
    units = None
    offset = 0
    n = len(data)
    while offset < n:
        length, rtype, dtype = struct.unpack_from(">HBB", data, offset)
        end = offset + length
        payload = data[offset + 4 : end]
        if rtype == 5:  # BGNSTR
            cur_start = offset
            cur_name = None
            cur_srefs = set()
        elif cur_start is not None:
            if rtype == 6:  # STRNAME
                cur_name = payload.rstrip(b"\x00").decode("ascii")
            elif rtype == 18:  # SNAME (referenced structure in SREF/AREF)
                cur_srefs.add(payload.rstrip(b"\x00").decode("ascii"))
            elif rtype == 7:  # ENDSTR
                cells[cur_name] = data[cur_start:end]
                srefs[cur_name] = cur_srefs
                cur_start = None
        elif rtype == 4:  # ENDLIB
            break
        else:
            header_records.append(data[offset:end])
            if rtype == 3:  # UNITS
                units = (parse_real8(payload[:8]), parse_real8(payload[8:]))
        offset = end
    return {
        "path": str(path),
        "sha256": sha256_bytes(data),
        "units": units,
        "header": header_records,
        "cells": cells,
        "srefs": srefs,
    }


def scale_structure_coords(struct_bytes: bytes, factor: int) -> bytes:
    if factor == 1:
        return struct_bytes
    out = bytearray()
    offset = 0
    n = len(struct_bytes)
    while offset < n:
        length, rtype, dtype = struct.unpack_from(">HBB", struct_bytes, offset)
        end = offset + length
        # XY (rtype=16, dtype=3 four-byte signed int)
        if rtype == 16 and dtype == 3:
            out.extend(struct_bytes[offset : offset + 4])
            coords = struct.unpack_from(f">{(length - 4)//4}i", struct_bytes, offset + 4)
            out.extend(struct.pack(f">{len(coords)}i", *[c * factor for c in coords]))
        else:
            out.extend(struct_bytes[offset:end])
        offset = end
    return bytes(out)


def main():
    top_gds = parse_gds(ROUTING_GDS)
    if TOP_NAME not in top_gds["cells"]:
        raise RuntimeError(f"Top cell {TOP_NAME} not found in {ROUTING_GDS}")

    vendors = {k: parse_gds(p) for k, p in VENDOR_GDS.items()}
    top_dbu_m = top_gds["units"][1]  # meters per database unit

    # Choose finest DBU across top and vendor libraries so scaling is strictly integer
    finest_dbu_m = min([top_dbu_m] + [v["units"][1] for v in vendors.values()])
    unit_header_src = top_gds if top_dbu_m == finest_dbu_m else next(
        v for v in vendors.values() if v["units"][1] == finest_dbu_m
    )

    def get_factor(src_dbu_m: Fraction) -> int:
        ratio = src_dbu_m / finest_dbu_m
        if ratio.denominator != 1:
            raise RuntimeError(f"Non-integer DBU ratio: {src_dbu_m} vs {finest_dbu_m}")
        return int(ratio.numerator)

    # Traverse reachable hierarchy from TOP_NAME
    merged_cells = {}
    source_ledger = {}
    missing = set()
    stack = [TOP_NAME]
    visited = set()

    while stack:
        cname = stack.pop()
        if cname in visited:
            continue
        visited.add(cname)

        if cname in top_gds["cells"]:
            fac = get_factor(top_dbu_m)
            merged_cells[cname] = scale_structure_coords(top_gds["cells"][cname], fac)
            source_ledger[cname] = "icc_routed"
            children = top_gds["srefs"][cname]
        else:
            found = None
            for vkey, vdata in vendors.items():
                if cname in vdata["cells"]:
                    found = (vkey, vdata)
                    break
            if found is None:
                missing.add(cname)
                continue
            vkey, vdata = found
            fac = get_factor(vdata["units"][1])
            merged_cells[cname] = scale_structure_coords(vdata["cells"][cname], fac)
            source_ledger[cname] = vkey
            children = vdata["srefs"][cname]

        for ch in sorted(children):
            if ch not in visited:
                stack.append(ch)

    if missing:
        raise RuntimeError(f"Missing GDS definitions for referenced cells: {sorted(missing)}")

    # Assemble final GDSII stream (children first, TOP_NAME last)
    out = bytearray()
    for rec in top_gds["header"]:
        rtype = rec[2]
        if rtype == 3:
            out.extend(unit_header_src["header"][[r[2] for r in unit_header_src["header"]].index(3)])
        else:
            out.extend(rec)

    ordered_names = [k for k in sorted(merged_cells) if k != TOP_NAME] + [TOP_NAME]
    for cname in ordered_names:
        out.extend(merged_cells[cname])
    out.extend(struct.pack(">HBB", 4, 4, 0))  # ENDLIB

    FINAL_GDS.parent.mkdir(parents=True, exist_ok=True)
    FINAL_GDS.write_bytes(bytes(out))

    report = {
        "top_cell": TOP_NAME,
        "output_gds": str(FINAL_GDS),
        "output_size_bytes": FINAL_GDS.stat().st_size,
        "output_sha256": sha256_bytes(bytes(out)),
        "dbu_meters": str(finest_dbu_m),
        "total_structures_merged": len(merged_cells),
        "icc_structures": sum(1 for v in source_ledger.values() if v == "icc_routed"),
        "stdcell_structures": sum(1 for v in source_ledger.values() if v == "stdcell_110a"),
        "io_structures": sum(1 for v in source_ledger.values() if v == "io_110a_9lm"),
        "missing_structures": sorted(missing),
        "vendor_sources": {k: {"path": v["path"], "sha256": v["sha256"]} for k, v in vendors.items()},
    }
    (PD_ROOT / "reports/gds/gds_merge_summary.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
