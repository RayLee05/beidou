#!/usr/bin/env python3
"""Initialize /temp2/proj/zyf/beidou/physical_design workspace, TechFile, Milkyway refs, and pre-CTS SDC."""

from pathlib import Path
import hashlib
import json
import re
import shutil
import subprocess
import tarfile

ZYF_ROOT = Path("/temp2/proj/zyf/beidou")
PD_ROOT = ZYF_ROOT / "physical_design"
LIB_ROOT = Path("/temp2/proj/yj/beidou/syn/lib/tsmc28")
IO_VENDOR_TAR = Path("/temp2/proj/yj/beidou/post/inputs/io_vendor.tar.gz")

EXPECTED_FINAL_V_SHA256 = "a7d8b9f3451bbef886812b9ffa41a5ad1209f85c2a32753c7ea3f172279e3906"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(8 * 1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def parse_io_lef_macros(lef_path: Path, prefixes) -> dict:
    macros = {}
    cur = None
    with lef_path.open("r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            s = line.strip()
            if s.startswith("MACRO "):
                name = s.split()[1]
                cur = name if name.startswith(prefixes) else None
                if cur:
                    macros[cur] = {}
            elif cur:
                if s.startswith("CLASS "):
                    macros[cur]["class"] = s.rstrip(";").strip()
                elif s.startswith("SIZE "):
                    m = re.search(r"SIZE\s+([0-9.]+)\s+BY\s+([0-9.]+)", s)
                    if m:
                        macros[cur]["width"] = float(m.group(1))
                        macros[cur]["height"] = float(m.group(2))
                elif s == f"END {cur}":
                    cur = None
    return macros


def restore_mw_copy(src: Path, dst: Path) -> int:
    if dst.exists() and (dst / "lib").exists():
        lock = dst / ".lock"
        if lock.exists():
            lock.unlink()
        return 0
    if dst.exists():
        shutil.rmtree(dst)
    shutil.copytree(str(src), str(dst), ignore=shutil.ignore_patterns(".lock"))
    restored = 0
    for sub in ("CEL", "FRAM"):
        sub_dir = dst / sub
        if not sub_dir.is_dir():
            continue
        for p in list(sub_dir.iterdir()):
            if p.is_file() and re.search(r"_\d+$", p.name):
                new_name = re.sub(r"_(\d+)$", r":\1", p.name)
                p.rename(p.with_name(new_name))
                restored += 1
    return restored


def prepare_io_mw(dst: Path) -> int:
    if dst.exists() and (dst / "lib").exists():
        lock = dst / ".lock"
        if lock.exists():
            lock.unlink()
        return len(list((dst / "FRAM").iterdir()))
    if dst.exists():
        shutil.rmtree(dst)
    dst.mkdir(parents=True, exist_ok=True)
    if IO_VENDOR_TAR.is_file():
        with tarfile.open(IO_VENDOR_TAR, "r:gz") as tf:
            members = [
                m for m in tf.getmembers()
                if m.isfile()
                and not m.name.startswith("/")
                and ".." not in Path(m.name).parts
                and Path(m.name).name != ".lock"
            ]
            tf.extractall(str(dst), members=members)
        return len(list((dst / "FRAM").iterdir()))
    raise FileNotFoundError(f"Missing {IO_VENDOR_TAR}")


def generate_9t_p140_tf(tech_out_dir: Path) -> Path:
    tech_out_dir.mkdir(parents=True, exist_ok=True)
    out_tf = tech_out_dir / "tsmcn28_9lm4X2Y2RUTRDL_9T_P140.tf"
    if out_tf.is_file():
        return out_tf
    prtf_root = (
        LIB_ROOT
        / "icc/technology/extracted/N28_PRTF_Syn_v1d5a.tar.gz_unpacked/N28_PRTF_Syn_v1d5a"
    )
    work_tmp = tech_out_dir / "_genprtf_work"
    if work_tmp.exists():
        shutil.rmtree(work_tmp)
    work_tmp.mkdir(parents=True)
    rel_tf = "PR_tech/Synopsys/TechFile/VHV/tsmcn28_9lm4X2Y2RUTRDL.tf"
    (work_tmp / "PR_tech/Synopsys/TechFile/VHV").mkdir(parents=True)
    shutil.copy2(prtf_root / rel_tf, work_tmp / rel_tf)
    shutil.copy2(prtf_root / "GenPRTF.tcl", work_tmp / "GenPRTF.tcl")
    subprocess.run(
        [
            "tclsh",
            "GenPRTF.tcl",
            "-InputPRTF",
            rel_tf,
            "-CellHeight",
            "9",
            "-HRP",
            "0.1",
            "-VRP",
            "0.14",
            "-GcellMultiple",
            "4",
        ],
        cwd=work_tmp,
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    generated = [
        p for p in work_tmp.rglob("*.tf")
        if p != (work_tmp / rel_tf)
    ]
    if not generated:
        # Some GenPRTF versions overwrite or emit in cwd
        generated = list(work_tmp.glob("*.tf"))
    if not generated:
        raise RuntimeError("GenPRTF.tcl did not emit a new .tf file")
    shutil.copy2(generated[0], out_tf)
    shutil.rmtree(work_tmp)
    return out_tf


def prepare_inputs(inputs_dir: Path) -> dict:
    inputs_dir.mkdir(parents=True, exist_ok=True)
    src_v = ZYF_ROOT / "logic_synth/output/final.v"
    src_sdc = ZYF_ROOT / "logic_synth/output/final.sdc"
    v_sha = sha256_file(src_v)
    if v_sha != EXPECTED_FINAL_V_SHA256:
        raise RuntimeError(f"final.v SHA256 mismatch: {v_sha}")
    dst_v = inputs_dir / "final.v"
    if dst_v.exists() or dst_v.is_symlink():
        dst_v.unlink()
    dst_v.symlink_to(src_v)

    # Create pre-CTS SDC (SDC 2.0, ideal clock before CTS)
    prects_lines = []
    removed = []
    for line in src_sdc.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if s.startswith("set sdc_version "):
            prects_lines.append("set sdc_version 2.0")
        elif s.startswith("set_propagated_clock ") or s.startswith("set_clock_transition "):
            removed.append(s)
        else:
            prects_lines.append(line)
    dst_sdc = inputs_dir / "design_prects.sdc"
    dst_sdc.write_text("\n".join(prects_lines) + "\n", encoding="utf-8")

    # Parse top module pad connections from final.v tail
    tail_text = subprocess.check_output(["tail", "-n", "600", str(src_v)], universal_newlines=True)
    in_pads = re.findall(
        r"PDDW04SDGZ_H_G\s+(g_input_pad_\d+__u_pad)\s*\([^;]*?\.PAD\(\s*([^)\s]+)\s*\)",
        tail_text,
        flags=re.S,
    )
    out_pads = re.findall(
        r"PDDW04SDGZ_H_G\s+(g_output_pad_\d+__u_pad)\s*\([^;]*?\.PAD\(\s*([^)\s]+)\s*\)",
        tail_text,
        flags=re.S,
    )
    pad_map = {"inputs": in_pads, "outputs": out_pads}
    (inputs_dir / "pad_port_map.json").write_text(json.dumps(pad_map, indent=2) + "\n")
    return {
        "final_v_sha256": v_sha,
        "removed_prects_sdc_lines": removed,
        "input_pad_count": len(in_pads),
        "output_pad_count": len(out_pads),
    }


def main():
    for d in ("inputs", "references", "scripts", "logs", "reports", "results", "sta", "gls", "gds", "checkpoints"):
        (PD_ROOT / d).mkdir(parents=True, exist_ok=True)

    io_lef = LIB_ROOT / "pad/icc_sef_9lm/TSMCHOME/digital/Back_End/lef/tphn28hpcpgv18_110a/mt_2/9lm/lef/tphn28hpcpgv18_9lm.lef"
    macros = parse_io_lef_macros(io_lef, ("PDDW04SDGZ", "PVDD", "PVSS", "PCORNER", "PFILLER"))

    std_src = LIB_ROOT / "icc/apt/extracted/TSMCHOME/digital/Back_End/milkyway/tcbn28hpcplusbwp40p140_110a/cell_frame_VHV_0d5_0/tcbn28hpcplusbwp40p140"
    std_dst = PD_ROOT / "references/tcbn28hpcplusbwp40p140"
    std_restored = restore_mw_copy(std_src, std_dst)

    io_dst = PD_ROOT / "references/tphn28hpcpgv18"
    io_fram_count = prepare_io_mw(io_dst)

    tf_path = generate_9t_p140_tf(PD_ROOT / "references/tech")
    tf_text = tf_path.read_text(encoding="utf-8", errors="ignore")
    unit_match = re.search(r'Tile\s+"unit"\s*\{[^}]*\}', tf_text, flags=re.S)

    inp_info = prepare_inputs(PD_ROOT / "inputs")

    summary = {
        "tf_path": str(tf_path),
        "tf_unit_tile": unit_match.group(0) if unit_match else "NOT_FOUND",
        "std_mw_restored_files": std_restored,
        "io_mw_fram_files": io_fram_count,
        "io_macros": macros,
        "inputs": inp_info,
    }
    (PD_ROOT / "reports/workspace_setup.json").write_text(json.dumps(summary, indent=2) + "\n")
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
