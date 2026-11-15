"""Render 04_六通道逻辑综合与功耗评估实验报告.md to a clean Word (.docx) report."""
from pathlib import Path
import re
from docx import Document
from docx.shared import Cm, Pt, RGBColor
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_CELL_VERTICAL_ALIGNMENT

ROOT = Path(__file__).resolve().parents[1]
REPORT_DIR = ROOT / 'deliverables' / '模块实验报告'
STEM = '04_六通道逻辑综合与功耗评估实验报告'


def set_font(run, size=11, bold=False):
    run.font.name = 'Times New Roman'
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.color.rgb = RGBColor(0, 0, 0)
    run._element.get_or_add_rPr().rFonts.set(qn('w:eastAsia'), '宋体')


def clean_md(text: str) -> str:
    text = re.sub(r'\[([^\]]+)\]\([^)]+\)', r'\1', text)
    return text.replace('`', '').replace('**', '').replace('<br>', '\n')


def add_body_paragraph(doc, text, indent=True):
    p = doc.add_paragraph()
    p.paragraph_format.first_line_indent = Cm(0.75 if indent else 0)
    p.paragraph_format.space_after = Pt(4)
    p.paragraph_format.line_spacing = Pt(18)
    p.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    set_font(p.add_run(clean_md(text)), 11, False)
    return p


def add_table(doc, rows):
    n = len(rows[0])
    width_map = {
        2: [4.5, 11.5],
        3: [4.8, 5.2, 6.0],
        4: [3.2, 2.8, 5.2, 4.8],
        5: [3.8, 2.8, 2.8, 3.0, 3.6],
        6: [2.8, 2.2, 2.2, 2.2, 2.2, 4.4],
        7: [3.4, 2.0, 2.0, 2.0, 2.4, 2.2, 2.0],
    }
    widths = width_map.get(n, [16.0 / n] * n)
    t = doc.add_table(rows=0, cols=n)
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.autofit = False
    for col, w in zip(t.columns, widths):
        col.width = Cm(w)

    b = OxmlElement('w:tblBorders')
    for side in ('top', 'left', 'bottom', 'right', 'insideH', 'insideV'):
        el = OxmlElement('w:' + side)
        for k, v in [('val', 'single'), ('sz', '4'), ('color', 'BFBFBF')]:
            el.set(qn('w:' + k), v)
        b.append(el)
    t._tbl.tblPr.append(b)

    margins = OxmlElement('w:tblCellMar')
    for side, val in [('top', '60'), ('bottom', '60'), ('left', '80'), ('right', '80')]:
        el = OxmlElement('w:' + side)
        el.set(qn('w:w'), val)
        el.set(qn('w:type'), 'dxa')
        margins.append(el)
    t._tbl.tblPr.append(margins)

    font_pt = 9.0 if n >= 6 else 9.5
    for r_idx, vals in enumerate(rows):
        row = t.add_row()
        row._tr.get_or_add_trPr().append(OxmlElement('w:cantSplit'))
        if r_idx == 0:
            row._tr.get_or_add_trPr().append(OxmlElement('w:tblHeader'))
        for cell, val, w in zip(row.cells, vals, widths):
            cell.width = Cm(w)
            cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
            p = cell.paragraphs[0]
            p.paragraph_format.first_line_indent = Cm(0)
            p.paragraph_format.space_after = Pt(0)
            p.paragraph_format.line_spacing = Pt(13)
            raw = val.strip()
            is_bold = (r_idx == 0) or raw.startswith('**')
            set_font(p.add_run(clean_md(raw)), font_pt, is_bold)
            if r_idx == 0:
                sh = OxmlElement('w:shd')
                sh.set(qn('w:fill'), 'EDEDED')
                cell._tc.get_or_add_tcPr().append(sh)

    sp = doc.add_paragraph()
    sp.paragraph_format.line_spacing = Pt(4)
    sp.paragraph_format.space_after = Pt(0)


def build():
    md_path = REPORT_DIR / f'{STEM}.md'
    docx_path = REPORT_DIR / f'{STEM}.docx'
    doc = Document()

    sec = doc.sections[0]
    sec.page_width = Cm(21.0)
    sec.page_height = Cm(29.7)
    sec.left_margin = sec.right_margin = Cm(2.5)
    sec.top_margin = sec.bottom_margin = Cm(2.15)
    sec.header_distance = Cm(0.8)
    sec.footer_distance = Cm(0.9)

    for name in ('Normal', 'Title', 'Heading 1', 'Heading 2'):
        s = doc.styles[name]
        s.font.name = 'Times New Roman'
        s.font.color.rgb = RGBColor(0, 0, 0)
        s.element.get_or_add_rPr().rFonts.set(qn('w:eastAsia'), '宋体')
        s.paragraph_format.first_line_indent = Cm(0)

    for border in list(doc.styles['Title'].element.iter(qn('w:pBdr'))):
        border.getparent().remove(border)
    doc.styles['Title'].font.underline = False

    for level, sz in ((1, 14), (2, 12)):
        s = doc.styles[f'Heading {level}']
        s.font.size = Pt(sz)
        s.font.bold = True
        s.paragraph_format.keep_with_next = True
        s.paragraph_format.space_before = Pt(8)
        s.paragraph_format.space_after = Pt(4)
        s.paragraph_format.line_spacing = Pt(20)

    hdr = sec.header.paragraphs[0]
    hdr.clear()
    hdr.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    set_font(hdr.add_run('北斗 B1I 六通道基带处理器　逻辑综合与功耗评估实验报告'), 9, False)

    ftr = sec.footer.paragraphs[0]
    ftr.clear()
    ftr.alignment = WD_ALIGN_PARAGRAPH.CENTER
    set_font(ftr.add_run('第 '), 9, False)
    fld = OxmlElement('w:fldSimple')
    fld.set(qn('w:instr'), 'PAGE')
    ftr._p.append(fld)
    set_font(ftr.add_run(' 页'), 9, False)

    lines = md_path.read_text(encoding='utf-8').splitlines()
    i = 0
    pending_pb = False
    while i < len(lines):
        raw = lines[i].rstrip()
        s = raw.strip()
        i += 1
        if not s:
            continue
        if s == '<!-- pagebreak -->':
            pending_pb = True
            continue
        if s.startswith('# '):
            p = doc.add_paragraph(style='Title')
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER
            p.paragraph_format.line_spacing = Pt(26)
            p.paragraph_format.space_after = Pt(8)
            set_font(p.add_run(clean_md(s[2:])), 18, True)
        elif s.startswith('## ') or s.startswith('### '):
            lvl = 2 if s.startswith('### ') else 1
            if pending_pb:
                doc.add_page_break()
                pending_pb = False
            p = doc.add_paragraph(style=f'Heading {lvl}')
            txt = s[4:] if lvl == 2 else s[3:]
            set_font(p.add_run(clean_md(txt)), 12 if lvl == 2 else 14, True)
        elif s.startswith('|'):
            if pending_pb:
                doc.add_page_break()
                pending_pb = False
            tbl_lines = [s]
            while i < len(lines) and lines[i].strip().startswith('|'):
                tbl_lines.append(lines[i].strip())
                i += 1
            parsed = [x.strip('|').split('|') for x in tbl_lines]
            rows = [r for idx, r in enumerate(parsed) if idx != 1]
            add_table(doc, rows)
        elif s.startswith('- ') or re.match(r'^\d+\.\s+', s):
            if pending_pb:
                doc.add_page_break()
                pending_pb = False
            p = doc.add_paragraph()
            p.paragraph_format.left_indent = Cm(0.6)
            p.paragraph_format.first_line_indent = Cm(-0.4)
            p.paragraph_format.space_after = Pt(3)
            p.paragraph_format.line_spacing = Pt(17)
            p.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
            bullet = '• ' if s.startswith('- ') else re.match(r'^(\d+\.\s+)', s).group(1)
            body = s[2:] if s.startswith('- ') else re.sub(r'^\d+\.\s+', '', s)
            set_font(p.add_run(bullet + clean_md(body)), 10.5, False)
        elif s.startswith('项目组实验报告'):
            p = doc.add_paragraph()
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER
            p.paragraph_format.space_after = Pt(10)
            set_font(p.add_run(clean_md(s)), 10.5, False)
        else:
            if pending_pb:
                doc.add_page_break()
                pending_pb = False
            add_body_paragraph(doc, s, indent=True)

    doc.save(docx_path)
    print(f'WROTE {docx_path} ({docx_path.stat().st_size} bytes)')


if __name__ == '__main__':
    build()
