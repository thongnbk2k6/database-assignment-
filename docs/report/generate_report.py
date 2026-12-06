# -*- coding: utf-8 -*-
"""Sinh báo cáo BTL2 (docs/report/BTL2_CGV_Report.docx) bằng python-docx.

Chạy:  python docs/report/generate_report.py
Yêu cầu: python-docx >= 1.1. Bảng thuộc tính (mục 2.1), số bản ghi mẫu (mục 2.3)
và mã SQL ở phụ lục được đọc trực tiếp từ thư mục sql/ tại thời điểm chạy.
Mục lục là trường TOC của Word: mở file và chọn Update Field (hoặc F9) để cập nhật.
"""
import re
from pathlib import Path

from docx import Document
from docx.enum.section import WD_ORIENT
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_CELL_VERTICAL_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_BREAK
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SQL = ROOT / "sql"
FIG = HERE / "figures"
OUT = HERE / "BTL2_CGV_Report.docx"

BODY_FONT = "Times New Roman"
CODE_FONT = "Consolas"

# =====================================================================
# Phân tích mã nguồn SQL
# =====================================================================

def parse_schema():
    """Trả về danh sách bảng theo thứ tự trong 01_schema.sql."""
    text = (SQL / "01_schema.sql").read_text(encoding="utf-8")
    tables = []
    for name, body in re.findall(r"CREATE TABLE (\w+) \(([\s\S]*?)\n\);", text):
        t = {"name": name, "cols": [], "pk": [], "fks": [], "nullable": []}
        body = re.sub(r"\n\s+REFERENCES", " REFERENCES", body)
        for raw in body.split("\n"):
            line = raw.strip().rstrip(",")
            if not line:
                continue
            m = re.match(r"PRIMARY KEY \(([^)]+)\)", line)
            if m:
                t["pk"] += [c.strip() for c in m.group(1).split(",")]
                continue
            m = re.search(r"FOREIGN KEY \(([^)]+)\)\s+REFERENCES (\w+)\(([^)]+)\)", line)
            if m:
                t["fks"].append(([c.strip() for c in m.group(1).split(",")], m.group(2)))
                continue
            if re.match(r"(CONSTRAINT|UNIQUE|KEY|\(|OR\b)", line):
                continue
            m = re.match(r"(\w+)\s+([A-Z]+(?:\(\d+(?:,\d+)?\))?)", line)
            if m:
                t["cols"].append((m.group(1), m.group(2)))
                if "PRIMARY KEY" in line:
                    t["pk"].append(m.group(1))
                elif "NOT NULL" not in line:
                    t["nullable"].append(m.group(1))
        tables.append(t)
    by_name = {t["name"]: t for t in tables}
    for child, cols, parent in re.findall(
            r"ALTER TABLE (\w+)\s+ADD CONSTRAINT \w+ FOREIGN KEY \(([^)]+)\) REFERENCES (\w+)\(", text):
        by_name[child]["fks"].append(([c.strip() for c in cols.split(",")], parent))
    # Cột thuộc khóa chính ghép thì không nullable
    for t in tables:
        t["nullable"] = [c for c in t["nullable"] if c not in t["pk"]]
    return tables


def count_seed_rows(tables):
    """Đếm số dòng mỗi bảng từ 02_seed.sql (INSERT ... VALUES). Hai bảng sinh bằng
    INSERT ... SELECT được suy ra từ số phòng, số ghế mỗi phòng và số suất chiếu."""
    text = (SQL / "02_seed.sql").read_text(encoding="utf-8")
    text = "\n".join(l for l in text.split("\n") if not l.lstrip().startswith("--"))
    counts = {t["name"]: 0 for t in tables}
    for m in re.finditer(r"INSERT INTO (\w+)\s*\(", text):
        table = m.group(1)
        # tìm cuối câu lệnh (dấu ; ngoài chuỗi)
        i, quote, depth = m.end(), False, 1
        stmt_start = m.start()
        while i < len(text):
            c = text[i]
            if c == "'":
                quote = not quote
            elif not quote and c == ";":
                break
            i += 1
        stmt = text[stmt_start:i]
        if re.search(r"\)\s*SELECT", stmt):
            continue  # SEAT, SHOWTIME_SEAT: xử lý riêng bên dưới
        values = stmt[stmt.index("VALUES") + 6:]
        n, depth, quote = 0, 0, False
        for c in values:
            if c == "'":
                quote = not quote
            elif not quote:
                if c == "(":
                    if depth == 0:
                        n += 1
                    depth += 1
                elif c == ")":
                    depth -= 1
        counts[table] += n
    seats_per_room = 4 * 6  # 4 hàng (A–D) x 6 ghế, theo 02_seed.sql
    counts["SEAT"] = counts["SCREENING_ROOM"] * seats_per_room
    counts["SHOWTIME_SEAT"] = counts["SHOWTIME"] * seats_per_room  # mọi phòng mẫu đều 24 ghế
    return counts


def sql_source(filename, cut_marker=None):
    """Đọc file SQL; bỏ khối chạy thử ở cuối (bắt đầu từ dòng '-- ====' ngay trước cut_marker)."""
    lines = (SQL / filename).read_text(encoding="utf-8").rstrip().split("\n")
    if cut_marker:
        for i, line in enumerate(lines):
            if cut_marker in line:
                j = i - 1 if i > 0 and lines[i - 1].startswith("-- ====") else i
                lines = lines[:j]
                break
    while lines and not lines[-1].strip():
        lines.pop()
    return lines

# =====================================================================
# Tiện ích định dạng Word
# =====================================================================

def set_fonts(rpr_owner, name):
    rpr = rpr_owner.get_or_add_rPr() if hasattr(rpr_owner, "get_or_add_rPr") else rpr_owner
    rfonts = rpr.find(qn("w:rFonts"))
    if rfonts is None:
        rfonts = OxmlElement("w:rFonts")
        rpr.insert(0, rfonts)
    for attr in ("w:asciiTheme", "w:hAnsiTheme", "w:eastAsiaTheme", "w:cstheme"):
        if rfonts.get(qn(attr)) is not None:
            del rfonts.attrib[qn(attr)]
    for attr in ("w:ascii", "w:hAnsi", "w:eastAsia", "w:cs"):
        rfonts.set(qn(attr), name)


def add_field(paragraph, instr, placeholder=""):
    def fld(kind):
        r = paragraph.add_run()
        e = OxmlElement("w:fldChar")
        e.set(qn("w:fldCharType"), kind)
        r._r.append(e)
        return r
    fld("begin")
    r = paragraph.add_run()
    it = OxmlElement("w:instrText")
    it.set(qn("xml:space"), "preserve")
    it.text = f" {instr} "
    r._r.append(it)
    fld("separate")
    if placeholder:
        paragraph.add_run(placeholder)
    fld("end")


def shade(element_pr, fill):
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), fill)
    element_pr.append(shd)


def setup_styles(doc):
    st = doc.styles
    normal = st["Normal"]
    normal.font.name = BODY_FONT
    normal.font.size = Pt(13)
    set_fonts(normal.element, BODY_FONT)
    pf = normal.paragraph_format
    pf.line_spacing = 1.3
    pf.space_after = Pt(6)
    pf.space_before = Pt(0)
    pf.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    rpr = normal.element.get_or_add_rPr()
    lang = OxmlElement("w:lang")
    lang.set(qn("w:val"), "vi-VN")
    lang.set(qn("w:eastAsia"), "vi-VN")
    rpr.append(lang)

    body = st.add_style("Body", 1)
    body.base_style = normal
    body.paragraph_format.first_line_indent = Cm(1)

    for name, size, italic, before, after in (("Heading 1", 16, False, 0, 12),
                                              ("Heading 2", 14, False, 12, 6),
                                              ("Heading 3", 13, True, 9, 3)):
        h = st[name]
        h.font.name = BODY_FONT
        h.font.size = Pt(size)
        h.font.bold = True
        h.font.italic = italic
        h.font.color.rgb = RGBColor(0, 0, 0)
        set_fonts(h.element, BODY_FONT)
        f = h.paragraph_format
        f.space_before = Pt(before)
        f.space_after = Pt(after)
        f.keep_with_next = True
        f.line_spacing = 1.15
        f.alignment = WD_ALIGN_PARAGRAPH.LEFT
        f.first_line_indent = Cm(0)

    cap = st["Caption"]
    cap.font.name = BODY_FONT
    cap.font.size = Pt(11)
    cap.font.bold = False
    cap.font.italic = False
    cap.font.color.rgb = RGBColor(0, 0, 0)
    set_fonts(cap.element, BODY_FONT)
    cap.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.CENTER
    cap.paragraph_format.space_before = Pt(3)
    cap.paragraph_format.space_after = Pt(9)
    cap.paragraph_format.line_spacing = 1.15

    code = st.add_style("Code", 1)
    code.base_style = normal
    code.font.name = CODE_FONT
    code.font.size = Pt(10)
    set_fonts(code.element, CODE_FONT)
    cpf = code.paragraph_format
    cpf.alignment = WD_ALIGN_PARAGRAPH.LEFT
    cpf.line_spacing = 1.0
    cpf.space_before = Pt(3)
    cpf.space_after = Pt(9)
    cpf.left_indent = Cm(0.2)
    ppr = code.element.get_or_add_pPr()
    bdr = OxmlElement("w:pBdr")
    for side in ("top", "left", "bottom", "right"):
        e = OxmlElement(f"w:{side}")
        e.set(qn("w:val"), "single")
        e.set(qn("w:sz"), "4")
        e.set(qn("w:space"), "4")
        e.set(qn("w:color"), "A6A6A6")
        bdr.append(e)
    ppr.append(bdr)
    shade(ppr, "F5F5F5")

    cell = st.add_style("Cell", 1)
    cell.base_style = normal
    cell.font.size = Pt(11)
    cell.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.LEFT
    cell.paragraph_format.line_spacing = 1.1
    cell.paragraph_format.space_after = Pt(0)

    toc_pf = None
    for lvl, indent in ((1, 0), (2, 0.6)):
        name = f"TOC {lvl}"
        s = st[name] if name in [x.name for x in st] else st.add_style(name, 1)
        s.base_style = normal
        s.paragraph_format.left_indent = Cm(indent)
        s.paragraph_format.space_after = Pt(3)
        s.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.LEFT
        s.font.bold = lvl == 1
    return toc_pf


INLINE = re.compile(r"(`[^`]+`|\*\*[^*]+\*\*)")


def add_inline(paragraph, text, size=None):
    """Hỗ trợ `mã` (Consolas) và **đậm** trong đoạn văn."""
    for part in INLINE.split(text):
        if not part:
            continue
        if part.startswith("`"):
            r = paragraph.add_run(part[1:-1])
            r.font.name = CODE_FONT
            set_fonts(r._r, CODE_FONT)
            r.font.size = Pt((size or 13) - 2)
        elif part.startswith("**"):
            r = paragraph.add_run(part[2:-2])
            r.bold = True
            if size:
                r.font.size = Pt(size)
        else:
            r = paragraph.add_run(part)
            if size:
                r.font.size = Pt(size)


class Report:
    def __init__(self):
        self.doc = Document()
        setup_styles(self.doc)
        sec = self.doc.sections[0]
        sec.page_height, sec.page_width = Cm(29.7), Cm(21.0)
        sec.left_margin, sec.right_margin = Cm(3), Cm(2)
        sec.top_margin, sec.bottom_margin = Cm(2), Cm(2)
        sec.different_first_page_header_footer = True
        fp = sec.footer.paragraphs[0]
        fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
        add_field(fp, "PAGE", "1")
        for r in fp.runs:
            r.font.size = Pt(11)
        self.counters = {}

    # ----- đoạn văn -----
    def p(self, text, style="Body", align=None):
        para = self.doc.add_paragraph(style=style)
        add_inline(para, text)
        if align is not None:
            para.alignment = align
        return para

    def h1(self, text, page_break=True):
        para = self.doc.add_heading(text, level=1)
        para.paragraph_format.page_break_before = page_break
        return para

    def h2(self, text):
        return self.doc.add_heading(text, level=2)

    def h3(self, text):
        return self.doc.add_heading(text, level=3)

    def bullets(self, items):
        for it in items:
            para = self.doc.add_paragraph(style="List Bullet")
            para.paragraph_format.space_after = Pt(3)
            para.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
            add_inline(para, it)

    def code(self, lines):
        if isinstance(lines, str):
            lines = lines.strip("\n").split("\n")
        para = self.doc.add_paragraph(style="Code")
        if len(lines) <= 28:
            para.paragraph_format.keep_together = True
        for i, line in enumerate(lines):
            r = para.add_run(line)
            if i < len(lines) - 1:
                r.add_break()
        return para

    # ----- đánh số bảng, hình -----
    def label(self, kind, chapter):
        key = (kind, chapter)
        self.counters[key] = self.counters.get(key, 0) + 1
        return f"{kind} {chapter}.{self.counters[key]}"

    def caption(self, label, text, above):
        para = self.doc.add_paragraph(style="Caption")
        if label:
            r = para.add_run(f"{label}. ")
            r.bold = True
        para.add_run(text)
        para.paragraph_format.keep_with_next = above
        return para

    # ----- bảng -----
    def table(self, label, title, headers, rows, widths, size=11, center_cols=()):
        prev = self.doc.paragraphs[-1] if self.doc.paragraphs else None
        if prev is not None and prev.style.name == "Body" and len(prev.text) < 260:
            prev.paragraph_format.keep_with_next = True
        if title is not None:
            self.caption(label, title, above=True)
        t = self.doc.add_table(rows=1, cols=len(headers))
        t.alignment = WD_TABLE_ALIGNMENT.CENTER
        t.autofit = False
        self._borders(t)
        hdr = t.rows[0]
        trpr = hdr._tr.get_or_add_trPr()
        th = OxmlElement("w:tblHeader")
        th.set(qn("w:val"), "true")
        trpr.append(th)
        for i, h in enumerate(headers):
            c = hdr.cells[i]
            self._cell(c, h, size, bold=True, center=True)
            shade(c._tc.get_or_add_tcPr(), "E7E6E6")
        for row in rows:
            cells = t.add_row().cells
            for i, v in enumerate(row):
                self._cell(cells[i], v, size, center=i in center_cols)
        for row in t.rows:
            cs = OxmlElement("w:cantSplit")
            row._tr.get_or_add_trPr().insert(0, cs)
            for i, w in enumerate(widths):
                row.cells[i].width = Cm(w)
        # khoảng cách sau bảng
        spacer = self.doc.add_paragraph(style="Cell")
        spacer.paragraph_format.space_after = Pt(6)
        return t

    def _cell(self, cell, value, size, bold=False, center=False):
        cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
        parts = value if isinstance(value, list) else [value]
        first = True
        for part in parts:
            para = cell.paragraphs[0] if first else cell.add_paragraph()
            first = False
            para.style = self.doc.styles["Cell"]
            if center:
                para.alignment = WD_ALIGN_PARAGRAPH.CENTER
            add_inline(para, str(part), size=size)
            if bold:
                for r in para.runs:
                    r.bold = True

    @staticmethod
    def _borders(table):
        tblpr = table._tbl.tblPr
        borders = OxmlElement("w:tblBorders")
        for side in ("top", "left", "bottom", "right", "insideH", "insideV"):
            e = OxmlElement(f"w:{side}")
            e.set(qn("w:val"), "single")
            e.set(qn("w:sz"), "4")
            e.set(qn("w:space"), "0")
            e.set(qn("w:color"), "7F7F7F")
            borders.append(e)
        tblpr.append(borders)
        mar = OxmlElement("w:tblCellMar")
        for side, w in (("left", 80), ("right", 80), ("top", 30), ("bottom", 30)):
            e = OxmlElement(f"w:{side}")
            e.set(qn("w:w"), str(w))
            e.set(qn("w:type"), "dxa")
            mar.append(e)
        tblpr.append(mar)

    # ----- hình -----
    def figure(self, label, title, path, width_cm):
        para = self.doc.add_paragraph()
        para.alignment = WD_ALIGN_PARAGRAPH.CENTER
        para.paragraph_format.keep_with_next = True
        para.paragraph_format.space_after = Pt(0)
        para.add_run().add_picture(str(path), width=Cm(width_cm))
        self.caption(label, title, above=False)

    def figure_placeholder(self, label, title, note):
        t = self.doc.add_table(rows=1, cols=1)
        t.alignment = WD_TABLE_ALIGNMENT.CENTER
        self._borders(t)
        c = t.rows[0].cells[0]
        c.width = Cm(15)
        tr = t.rows[0]._tr.get_or_add_trPr()
        h = OxmlElement("w:trHeight")
        h.set(qn("w:val"), str(int(Cm(5).twips if hasattr(Cm(5), 'twips') else 2835)))
        h.set(qn("w:hRule"), "atLeast")
        tr.append(h)
        c.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
        para = c.paragraphs[0]
        para.style = self.doc.styles["Cell"]
        para.alignment = WD_ALIGN_PARAGRAPH.CENTER
        r = para.add_run(f"[CẦN BỔ SUNG ẢNH] {note}")
        r.italic = True
        r.font.color.rgb = RGBColor(0x59, 0x59, 0x59)
        self.caption(label, title, above=False)

    def page_break(self):
        self.doc.add_paragraph().add_run().add_break(WD_BREAK.PAGE)

    def save(self):
        self.doc.save(OUT)

# =====================================================================
# Nội dung báo cáo
# =====================================================================

MEMBERS = [
    ("Đồng Minh Phú", "2412661"),
    ("Nguyễn Đức Thọ", "2413358"),
    ("Nguyễn Triệu Phú", "2412677"),
    ("Hà Ngọc Khải", "2411553"),
    ("Nguyễn Hoàng Thông", "2413364"),
]


def cover(R):
    d = R.doc
    def line(text, size, bold=True, before=0, after=0, color=None):
        para = d.add_paragraph()
        para.alignment = WD_ALIGN_PARAGRAPH.CENTER
        para.paragraph_format.space_before = Pt(before)
        para.paragraph_format.space_after = Pt(after)
        para.paragraph_format.line_spacing = 1.15
        r = para.add_run(text)
        r.bold = bold
        r.font.size = Pt(size)
        if color:
            r.font.color.rgb = color
        return para
    navy = RGBColor(0x1F, 0x38, 0x64)
    line("ĐẠI HỌC QUỐC GIA TP. HỒ CHÍ MINH", 14, after=4, before=24, color=navy)
    line("TRƯỜNG ĐẠI HỌC BÁCH KHOA", 14, after=4, color=navy)
    line("KHOA KHOA HỌC VÀ KỸ THUẬT MÁY TÍNH", 14, after=36, color=navy)
    para = d.add_paragraph()
    para.alignment = WD_ALIGN_PARAGRAPH.CENTER
    para.add_run().add_picture(str(FIG / "logo_bk.png"), width=Cm(5))
    para.paragraph_format.space_after = Pt(48)

    def ruled(text, size, top):
        para = d.add_paragraph()
        para.alignment = WD_ALIGN_PARAGRAPH.LEFT
        para.paragraph_format.space_after = Pt(6)
        para.paragraph_format.line_spacing = 1.15
        r = para.add_run(text)
        r.bold = True
        r.font.size = Pt(size)
        r.font.color.rgb = navy
        ppr = para._p.get_or_add_pPr()
        bdr = OxmlElement("w:pBdr")
        e = OxmlElement("w:bottom")
        e.set(qn("w:val"), "single"); e.set(qn("w:sz"), "8"); e.set(qn("w:space"), "4"); e.set(qn("w:color"), "1F3864")
        bdr.append(e)
        if top:
            pass
        ppr.append(bdr)
    ruled("HỆ CƠ SỞ DỮ LIỆU", 16, False)
    ruled("BÀI TẬP LỚN 2: HIỆN THỰC CƠ SỞ DỮ LIỆU VÀ ỨNG DỤNG QUẢN LÝ HỆ THỐNG ĐẶT VÉ XEM PHIM CGV", 16, False)

    t = d.add_table(rows=len(MEMBERS) + 1, cols=2)
    t.alignment = WD_TABLE_ALIGNMENT.RIGHT
    rows = [("Supervisor:", "Thầy Dương Huỳnh Anh Đức")] + [
        ("Students:" if i == 0 else "", f"{n} - {s}") for i, (n, s) in enumerate(MEMBERS)]
    for row, (a, b) in zip(t.rows, rows):
        for cell, text, w, bold in ((row.cells[0], a, 3.2, True), (row.cells[1], b, 7.5, False)):
            cell.width = Cm(w)
            para = cell.paragraphs[0]
            para.paragraph_format.space_after = Pt(4)
            para.alignment = WD_ALIGN_PARAGRAPH.LEFT
            r = para.add_run(text)
            r.bold = bold
    sp = d.add_paragraph()
    sp.paragraph_format.space_before = Pt(70)
    line("HO CHI MINH CITY, DECEMBER 2026", 12, color=navy)
    R.page_break()


def assignment(R):
    # Theo bản nhóm đã chỉnh trong Word ngày 06/12/2026: bỏ đoạn dẫn, chú thích bảng, cột "Đóng góp" và ghi chú.
    R.h1("Phân công công việc", page_break=False)
    R.doc.add_paragraph("Github: https://github.com/thongnbk2k6/database-assignment-")
    R.table(None, None,
            ["Thành viên", "Đối tượng SQL và phần việc", "Bằng chứng"],
            [
                ["Đồng Minh Phú – 2412661",
                 ["2.2.1: `trg_PriceRule_BeforeInsert_Overlap`, `trg_PriceRule_BeforeUpdate_Overlap`",
                  "2.4: `fn_GiaVeApDung`", "Kiểm thử: `tests/price_rule.sql`, `tests/run_price_rule.py`"],
                 "Commit 19ab03a (PhuDongMinh)"],
                ["Nguyễn Đức Thọ – 2413358",
                 ["2.1: `sp_ThemPhim`, `sp_SuaPhim`, `sp_XoaPhim`", "Kiểm thử: `tests/test_cgv.sql`"],
                 "Commit e210939, 5ba788c, 880969e"],
                ["Nguyễn Triệu Phú – 2412677",
                 ["2.3: `sp_SearchMovies`", "2.4: `fn_AvailablePoints`"],
                 "Commit f582c3d, (phudayyy);"],
                ["Hà Ngọc Khải – 2411553",
                 ["2.2.2: bốn trigger tính `SucChua`", "Phần 3: backend Express, frontend React"],
                 "Commit d9645b2, 1396f3a, adb0c6b"],
                ["Nguyễn Hoàng Thông – 2413364",
                 ["1.1, 1.2: `01_schema.sql`, `02_seed.sql`",
                  "2.3: `sp_ThongKeLapDayGhe` (xem ghi chú)"],
                 "Commit db0c9f0, 799f699; `backend/README.md` gọi thủ tục thống kê là “2.3 của Thông”"],
            ], [3.6, 6.4, 4.0], size=10)


def toc(R):
    para = R.doc.add_paragraph()
    para.paragraph_format.page_break_before = True
    para.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r = para.add_run("MỤC LỤC")
    r.bold = True
    r.font.size = Pt(16)
    para = R.doc.add_paragraph(style="Cell")
    add_field(para, 'TOC \\o "1-2" \\h \\z \\u', "Mở tài liệu trong Word và chọn Update Field để cập nhật mục lục.")


def chapter1(R):
    R.h1("1. Giới thiệu")
    R.p("Đề tài của nhóm là hệ thống quản lý chuỗi rạp và đặt vé xem phim theo mô hình CGV. Ở Bài tập lớn 1, "
        "nhóm đã khảo sát nghiệp vụ, xây dựng ERD và lược đồ quan hệ gồm 27 quan hệ cùng 15 ràng buộc ngữ "
        "nghĩa RB1–RB15. Bài tập lớn 2 hiện thực thiết kế đó trên MySQL 8.0 theo ba nhóm yêu cầu của spec: tạo "
        "bảng, ràng buộc và dữ liệu mẫu (phần 1); viết thủ tục, trigger và hàm (phần 2); xây dựng ứng dụng kết "
        "nối cơ sở dữ liệu (phần 3).")
    R.p("Phạm vi cơ sở dữ liệu bao gồm toàn bộ 27 bảng của lược đồ BTL1. Các đối tượng lập trình ở phần 2 tập "
        "trung vào bốn nghiệp vụ: quản lý phim (bảng `MOVIE` được chọn cho yêu cầu 2.1), quy tắc giá vé "
        "(`PRICE_RULE`), sức chứa và tỷ lệ lấp đầy phòng chiếu, điểm thưởng thành viên. Ứng dụng minh họa "
        "Cinema Admin có phạm vi hẹp hơn: ba màn hình dành cho quản trị viên gồm quản lý phim, tra cứu suất "
        "chiếu kèm bảng giá, thống kê lấp đầy ghế. Các luồng đặt vé, giữ ghế, thanh toán, đăng nhập và phân "
        "quyền chỉ tồn tại ở mức lược đồ và dữ liệu mẫu, chưa có thủ tục hay giao diện tương ứng.")


def chapter2(R, tables, counts):
    R.h1("2. Hiện thực cơ sở dữ liệu")
    R.h2("2.1. Lược đồ cơ sở dữ liệu")
    R.p("Tệp `sql/01_schema.sql` tạo cơ sở dữ liệu `cgv_db` với bảng mã `utf8mb4` và collation "
        "`utf8mb4_unicode_ci`, sau đó tạo 27 bảng InnoDB tương ứng một-một với 27 quan hệ của lược đồ BTL1. "
        "Thực thể mạnh dùng khóa thay thế `INT AUTO_INCREMENT`, riêng `VOUCHER` dùng mã voucher dạng chuỗi làm "
        "khóa. Ba thực thể yếu giữ khóa ghép theo thiết kế: `SCREENING_ROOM(MaRap, SoPhong)`, "
        "`SEAT(MaRap, SoPhong, KyHieuHang, SoGhe)` và `POINT_HISTORY(MaTKKhachHang, SoThuTu)`. Các thuộc tính "
        "liệt kê như trạng thái, loại phòng, định dạng chiếu dùng `VARCHAR` kèm `CHECK` thay vì kiểu `ENUM`. "
        "Số tiền dùng `DECIMAL(12,0)` vì đơn vị là đồng; `VOUCHER.MucGiam` dùng `DECIMAL(12,2)` vì có thể là "
        "phần trăm.")
    lbl = R.label("Bảng", "2")
    R.p(f"{lbl} liệt kê đầy đủ thuộc tính và kiểu dữ liệu của từng bảng; bảng được sinh tự động từ "
        "`01_schema.sql`. Khóa chính được gạch chân trong sơ đồ ở Hình 2.1; các cột cho phép NULL được liệt kê "
        "ở mục 2.2.")
    rows = []
    for t in tables:
        cols = ", ".join(f"{c} {ty}" for c, ty in t["cols"])
        fks = [f"({', '.join(c)}) → {p}" if len(c) > 1 else f"{c[0]} → {p}" for c, p in t["fks"]]
        rows.append([f"`{t['name']}`", cols, ", ".join(t["pk"]), fks or "—"])
    R.table(lbl, "Các bảng của cgv_db (sinh từ sql/01_schema.sql)",
            ["Bảng", "Thuộc tính và kiểu dữ liệu", "Khóa chính", "Khóa ngoại"], rows,
            [3.1, 6.6, 2.6, 3.7], size=9)

    lblf = R.label("Hình", "2")
    R.p(f"{lblf} biểu diễn lược đồ quan hệ, cũng được sinh từ `01_schema.sql`. Mỗi bảng chỉ hiển thị thuộc "
        "tính khóa chính (PK) và khóa ngoại (FK); mũi tên đi từ bảng chứa khóa ngoại đến bảng được tham chiếu.")
    R.figure(lblf, "Lược đồ quan hệ của cgv_db (thuộc tính khóa, sinh từ sql/01_schema.sql)",
             FIG / "schema_diagram.png", 15.5)

    lbl = R.label("Bảng", "2")
    R.p(f"So với lược đồ ở mục 3 của báo cáo BTL1, tên bảng và phần lớn thuộc tính được giữ nguyên. Các thay đổi "
        f"được tóm tắt trong {lbl}. Hai nhóm thay đổi có ý nghĩa thiết kế. Nhóm thứ nhất bổ sung thuộc tính "
        "mà phần mô tả 1.2.2 của BTL1 đã nêu nhưng lược đồ quan hệ bỏ sót, như cấp quyền của quản trị viên, "
        "kênh bán và nhân viên lập đơn, nhân viên soát vé. Nhóm thứ hai thay một số khóa ngoại đơn bằng khóa "
        "ngoại ghép để chuyển một phần ràng buộc ngữ nghĩa RB4 và RB13 thành ràng buộc tham chiếu; để làm được "
        "điều này, bảng được tham chiếu phải có thêm khóa `UNIQUE` ghép làm đích.")
    R.table(lbl, "Khác biệt giữa lược đồ hiện thực và lược đồ BTL1",
            ["Bảng", "Thay đổi", "Lý do"],
            [
                ["`ADMIN`", "Thêm `CapQuyen TINYINT` (1–3)", "BTL1 mục 1.2.2 nêu quản trị viên có cấp quyền riêng"],
                ["`STAFF`", "Thêm `UNIQUE(MaTaiKhoan, MaRap)`; FK giám sát thành `(MaTKGiamSat, MaRap)` → `STAFF`; "
                            "`CHECK` không tự giám sát", "RB13: người giám sát phải cùng rạp"],
                ["`CINEMA`", "`MaTKQuanLy` có `UNIQUE`; FK `(MaTKQuanLy, MaRap)` → `STAFF`",
                 "RB13: quản lý phải làm tại rạp; `UNIQUE` thể hiện bản số 1:1 của liên kết Quản lý"],
                ["`SCREENING_ROOM`", "Thêm `SucChua INT NOT NULL DEFAULT 0`",
                 "Thuộc tính dẫn xuất ở BTL1, được lưu và duy trì bằng trigger (mục 3.2)"],
                ["`SHOWTIME`", "Thêm `UNIQUE(MaSuatChieu, MaRap, SoPhong)`", "Đích của FK ghép từ `SHOWTIME_SEAT`"],
                ["`SHOWTIME_SEAT`", "FK `(MaSuatChieu, MaRap, SoPhong)` → `SHOWTIME`; `(MaDon, MaSuatChieu)` → `BOOKING`",
                 "RB4: ghế thuộc phòng của suất; đơn giữ ghế cùng suất"],
                ["`BOOKING`", "Thêm `KenhBan`, `MaTKNhanVienLap`, `UNIQUE(MaDon, MaSuatChieu)`",
                 "BTL1 mục 1.2.2: đơn tại quầy ghi nhân viên lập; đích FK ghép"],
                ["`TICKET`", "Thêm `MaTKNhanVienSoat`; FK `(MaDon, MaSuatChieu)` → `BOOKING`",
                 "BTL1 mục 1.2.2: lưu nhân viên soát vé; RB4"],
                ["`PAYMENT`", "Chỉ mục duy nhất hàm `uq_payment_thanhcong`", "RB8: mỗi đơn tối đa một thanh toán thành công"],
                ["Thuộc tính dẫn xuất khác", "Không lưu: tuổi, điểm hiện có, tổng chi tiêu năm, điểm đánh giá trung bình, "
                 "giờ kết thúc suất, số ghế còn trống, tổng tiền đơn, số lượt dùng voucher",
                 "Tính khi truy vấn; điểm hiện có do `fn_AvailablePoints` tính"],
            ], [3.0, 7.0, 6.0], size=10)

    R.h2("2.2. Ràng buộc toàn vẹn")
    R.p("Ràng buộc được đặt ở tầng lược đồ khi có thể. Cả 27 bảng có khóa chính. Lược đồ khai báo 40 khóa ngoại, "
        "trong đó 12 khóa dùng `ON DELETE CASCADE` cho các dòng phụ thuộc hoàn toàn vào dòng cha (lớp con của "
        "`USER_ACCOUNT` trừ `STAFF`, thể loại và diễn viên của phim, đánh giá, phòng và ghế, ghế theo suất, chi "
        "tiết sản phẩm và voucher của đơn, lịch sử điểm). Các khóa ngoại còn lại dùng hành vi mặc định "
        "`RESTRICT`, nên không thể xóa phim, suất chiếu hay đơn đã có dữ liệu phát sinh. Có 12 ràng buộc "
        "`UNIQUE` một cột (ví dụ `Email`, `MaDatVe`, `MaQR`), 4 khóa `UNIQUE` ghép làm đích cho khóa ngoại "
        "ghép và một chỉ mục duy nhất trên biểu thức. Lược đồ đặt tên cho 43 ràng buộc `CHECK`; MySQL chỉ "
        "thực thi `CHECK` từ phiên bản 8.0.16, vì vậy README yêu cầu tối thiểu phiên bản này.")
    R.p("Quan hệ vòng giữa `CINEMA` (cần người quản lý) và `STAFF` (cần rạp) được giải quyết bằng cách tạo "
        "khóa ngoại `fk_cinema_quanly` bằng `ALTER TABLE` sau khi tạo `STAFF`; tệp dữ liệu mẫu tạm tắt "
        "`FOREIGN_KEY_CHECKS` khi chèn hai bảng này. RB8 được hiện thực bằng chỉ mục duy nhất trên biểu thức "
        "`IF(TrangThai = 'THANH_CONG', MaDon, NULL)`: các thanh toán thất bại có giá trị NULL nên không bị giới "
        "hạn, còn thanh toán thành công thứ hai của cùng một đơn vi phạm tính duy nhất.")
    lbl = R.label("Bảng", "2")
    R.p(f"{lbl} phân nhóm các ràng buộc `CHECK`. Nhóm ràng buộc liên thuộc tính quan trọng nhất là "
        "`chk_ss_trangthai`, hiện thực trực tiếp RB14: trạng thái `TRONG` buộc `MaDon` và `ThoiDiemHetHanGiu` "
        "cùng NULL, `DANG_GIU` buộc cả hai khác NULL, `DA_DAT` buộc có `MaDon` và không có hạn giữ.")
    R.table(lbl, "Phân nhóm 43 ràng buộc CHECK",
            ["Nhóm", "Ràng buộc", "Ví dụ điều kiện"],
            [
                ["Miền giá trị liệt kê (16)", "Loại và trạng thái tài khoản, giới tính, độ tuổi, trạng thái phim, trạng thái "
                 "hiển thị đánh giá, loại phòng, định dạng chiếu (`SHOWTIME`, `PRICE_RULE`), khung giờ, trạng thái suất, "
                 "đơn, vé, thanh toán, phương thức thanh toán, loại biến động điểm",
                 "`GioiHanDoTuoi IN ('P','K','T13','T16','T18')`"],
                ["Miền giá trị số (16)", "Ngưỡng và tỷ lệ tích điểm, cấp quyền, thời lượng, số sao, sức chứa, số ghế, giá "
                 "quy tắc, đơn giá vé, đơn giá sản phẩm, số lượng và đơn giá trong chi tiết đơn, số tiền thanh toán, "
                 "giá trị đơn tối thiểu và giới hạn số lần dùng voucher, số tiền giảm",
                 "`SoSao BETWEEN 1 AND 5`, `MucGia > 0`"],
                ["Liên thuộc tính (11)", "`chk_staff_giamsat`, `chk_price_hieuluc`, `chk_booking_kenh`, `chk_booking_diem`, "
                 "`chk_booking_han`, `chk_ss_trangthai`, `chk_ticket_soat`, `chk_payment_cong`, `chk_voucher_ngay`, "
                 "`chk_voucher_muc`, `chk_ph_dau`",
                 "`KenhBan = 'ONLINE'` thì phải có khách và không có nhân viên lập"],
            ], [3.2, 8.3, 4.5], size=10)
    nullable = [f"{t['name']}.{c}" for t in tables for c in t["nullable"]]
    R.p("Mọi cột không thuộc khóa chính đều `NOT NULL`, trừ " + str(len(nullable)) + " cột sau, "
        "tương ứng với thuộc tính tùy chọn hoặc phụ thuộc trạng thái: " + ", ".join(f"`{c}`" for c in nullable) + ".")

    lbl = R.label("Bảng", "2")
    R.p(f"{lbl} đối chiếu RB1–RB15 và các ràng buộc khác nêu trong BTL1 với cơ chế hiện thực. Trong 15 ràng buộc "
        "ngữ nghĩa, ba ràng buộc được hiện thực đầy đủ (RB9, RB14, RB15), sáu ràng buộc được hiện thực một "
        "phần và sáu ràng buộc chưa hiện thực. README ghi các ràng buộc cần trigger được “để cho phần 2”, nhưng "
        "phần 2 chỉ hiện thực RB15; RB1, RB3, RB6, RB7 và RB10 hiện chỉ đúng trên dữ liệu mẫu nhờ dữ liệu được "
        "soạn thủ công.")
    R.table(lbl, "Đối chiếu ràng buộc ngữ nghĩa của BTL1 với hiện thực",
            ["RB", "Nội dung", "Cơ chế hiện thực", "Mức độ"],
            [
                ["RB1", "Hai suất cùng phòng không chồng lấn, cách nhau ít nhất 15 phút",
                 "Không có trigger hay thủ tục; ca D09 trong `tests/test_cgv.sql` chỉ kiểm tra dữ liệu mẫu", "Chưa hiện thực"],
                ["RB2", "Định dạng suất phải được phòng hỗ trợ",
                 "`CHECK` miền giá trị trên từng bảng; không có kiểm tra liên bảng (ca D08 chỉ kiểm tra dữ liệu mẫu)", "Chưa hiện thực"],
                ["RB3", "Chỉ mở đơn cho suất đang mở bán, chưa bắt đầu", "Không có", "Chưa hiện thực"],
                ["RB4", "Ghế thuộc đúng phòng và suất của đơn",
                 "FK ghép `fk_ss_showtime`, `fk_ss_booking`, `fk_ticket_ss`, `fk_ticket_booking`. Chưa ràng buộc vé chỉ gắn với "
                 "ghế `DA_DAT` của chính đơn chứa vé", "Một phần"],
                ["RB5", "Không bán trùng ghế",
                 "Khóa chính của `SHOWTIME_SEAT` (một dòng, một `MaDon` cho mỗi ghế–suất) và `uq_ticket_ghe`. Không có thủ tục "
                 "giữ ghế hay chốt đơn kiểm tra đơn còn hiệu lực", "Một phần"],
                ["RB6", "Tối đa 8 ghế mỗi đơn", "Không có", "Chưa hiện thực"],
                ["RB7", "Hết hạn giữ thì giải phóng ghế",
                 "Không có `EVENT` hay thủ tục. `sp_ThongKeLapDayGhe` và `fn_AvailablePoints` chỉ bỏ qua ghế, điểm quá hạn khi đọc",
                 "Chưa hiện thực"],
                ["RB8", "Đúng một thanh toán thành công, số tiền khớp",
                 "`uq_payment_thanhcong`; chưa kiểm tra số tiền và chưa chống phát hành vé lặp", "Một phần"],
                ["RB9", "Giá trị voucher hợp lệ", "`chk_voucher_ngay`, `chk_voucher_muc`, `chk_voucher_min`, `chk_voucher_gh`", "Đầy đủ"],
                ["RB10", "Điều kiện dùng voucher", "Không có", "Chưa hiện thực"],
                ["RB11", "Điểm dùng không vượt điểm khả dụng; khách lẻ không dùng điểm",
                 "`chk_booking_diem` cho vế khách lẻ. `fn_AvailablePoints` tính điểm khả dụng nhưng không được gọi trong ràng "
                 "buộc nào; chưa kiểm tra tổng giảm không vượt tổng tiền", "Một phần"],
                ["RB12", "Chỉ đánh giá phim đã xem; mỗi phim một lần; 1–5 sao",
                 "`chk_review_sao`, khóa chính `(MaTKKhachHang, MaPhim)`; điều kiện có vé đã soát chưa kiểm tra", "Một phần"],
                ["RB13", "Quản lý và giám sát cùng rạp; không có chu trình",
                 "FK ghép qua `uq_staff_rap`; `chk_staff_giamsat` chặn tự giám sát; chu trình dài từ hai cạnh chưa bị chặn", "Một phần"],
                ["RB14", "Nhất quán trạng thái ghế", "`chk_ss_trangthai`; thứ tự chuyển trạng thái không ràng buộc", "Đầy đủ"],
                ["RB15", "Hiệu lực và chống chồng lấn quy tắc giá",
                 "`NOT NULL`, `chk_price_hieuluc`, hai trigger ở mục 3.2", "Đầy đủ trong một phiên; có lỗi đồng thời (mục 3.2)"],
                ["Khác", "Đặc biệt hóa toàn phần, rời nhau của `USER_ACCOUNT`",
                 "`chk_user_loai` chỉ giới hạn miền `LoaiTaiKhoan`; không kiểm tra dòng lớp con tương ứng", "Chưa hiện thực"],
                ["Khác", "Phim thuộc ít nhất một thể loại",
                 "Chỉ kiểm tra trong `sp_ThemPhim`, `sp_SuaPhim`; `INSERT` trực tiếp vào `MOVIE` không bị chặn", "Một phần (tầng thủ tục)"],
                ["Khác", "Đơn tại quầy ghi nhân viên lập; vé lưu đơn giá và thông tin soát",
                 "`chk_booking_kenh`, cột `TICKET.DonGia`, `chk_ticket_soat`", "Đầy đủ"],
            ], [1.3, 4.2, 8.0, 2.5], size=10)
    R.p("Không có ràng buộc nào chỉ được kiểm tra ở tầng ứng dụng: các kiểm tra trên form (độ dài tên phim, "
        "ngôn ngữ, tỷ lệ 0–100) lặp lại kiểm tra đã có trong thủ tục hoặc lược đồ, nhằm báo lỗi sớm cho người "
        "dùng. Ngược lại, hai quy tắc chỉ tồn tại ở tầng thủ tục chứ không ở tầng bảng: phim phải có ít nhất "
        "một thể loại, và không được đổi thời lượng phim khi còn suất chiếu đang mở bán. Hai quy tắc này có "
        "thể bị bỏ qua nếu ghi trực tiếp vào bảng.")

    R.h2("2.3. Dữ liệu mẫu")
    R.p("Tệp `sql/02_seed.sql` lấy ngày 06/11/2026 làm mốc “hiện tại”. Dữ liệu gồm 5 rạp với 7 phòng (một phòng "
        "IMAX, một phòng 4DX, còn lại là phòng thường); rạp 4 và 5 mới được tiếp nhận ngày 01/11/2026, mỗi rạp "
        "một phòng và chưa có suất chiếu. Mỗi phòng có 24 ghế sinh bằng `CROSS JOIN` (hàng A, B ghế thường, "
        "hàng C ghế VIP, hàng D ghế đôi). Chín suất chiếu bao phủ ba trạng thái: suất 1–3 đã chiếu, suất 4–8 "
        "đang mở bán, suất 9 bị hủy. Mười bốn đơn đặt vé được soạn để minh họa các nhánh nghiệp vụ: đơn trực "
        "tuyến và tại quầy, khách lẻ, dùng voucher theo hạng thành viên, dùng điểm, thanh toán thất bại rồi thử "
        "lại, đơn đang giữ ghế, đơn hết hạn và đơn bị hủy theo suất. Đơn giá vé khớp với `PRICE_RULE` tương ứng, "
        "và số tiền thanh toán bằng tiền vé cộng sản phẩm trừ voucher và điểm (một điểm bằng 1.000 đồng); ví dụ "
        "đơn 14 có 240.000 + 119.000 − 10% = 323.100 đồng, khớp với `PAYMENT` số 14, và khách 17 (hạng VIP, "
        "tích 7%) được cộng 22 điểm.")
    R.p("Các bảng danh mục được bổ sung theo nghiệp vụ, không thêm dòng giả: hai hạng thành viên cao hơn VVIP "
        "(`PLATINUM`, `DIAMOND`) kèm các voucher hạng dưới được hưởng; hai loại vé “Người cao tuổi”, “Thành viên "
        "U22” có quy tắc giá 2D cho ghế thường; hai loại ghế “Ghế nằm”, “Ghế cho người khuyết tật” chưa được gán "
        "cho ghế nào và chưa có quy tắc giá; ba tài khoản quản trị với cấp quyền khác nhau, trong đó một tài "
        "khoản đã bị khóa; voucher `THANHVIENMOI` chỉ dành cho hạng MEMBER. Ba đơn mới (12–14) dùng ba voucher "
        "khác nhau, và hai đánh giá mới đều có vé đã soát của đúng phim (RB12), trong đó một đánh giá ở trạng "
        "thái ẩn.")
    R.p("Thứ tự nạp tệp ảnh hưởng đến dữ liệu mẫu. Tệp 02 chạy trước khi trigger ở tệp 04 và 05 tồn tại, nên "
        "`SucChua` bằng 0 sau khi nạp dữ liệu và chỉ được đồng bộ thành 24 bởi câu `UPDATE` ở cuối tệp 04; "
        "tương tự, 17 quy tắc giá mẫu không đi qua trigger RB15. Kết quả ca `SEED RB15` trong tệp kết quả kiểm "
        "thử xác nhận dữ liệu giá mẫu không có cặp chồng lấn.")
    lbl = R.label("Bảng", "2")
    below = [n for n, c in counts.items() if c < 5]
    R.p(f"{lbl} thống kê số bản ghi của từng bảng. Số liệu được đếm từ các câu `INSERT` trong `02_seed.sql` khi "
        "sinh báo cáo; hai bảng `SEAT` và `SHOWTIME_SEAT` được suy ra từ số phòng, số ghế mỗi phòng và số suất. "
        "Số liệu trùng với kết quả `SELECT COUNT(*)` trên cơ sở dữ liệu vừa nạp. "
        + (f"Có {len(below)} bảng chưa đạt yêu cầu tối thiểu 5 bản ghi của spec 1.2: "
           + ", ".join(f"`{n}` ({counts[n]})" for n in below) + "." if below else
           "Cả 27 bảng đều có ít nhất 5 bản ghi theo yêu cầu 1.2 của spec."))
    rows = [[f"`{t['name']}`", str(counts[t["name"]])] for t in tables]
    half = (len(rows) + 1) // 2
    merged = []
    for i in range(half):
        right = rows[i + half] if i + half < len(rows) else ["", ""]
        merged.append(rows[i] + right)
    R.table(lbl, "Số bản ghi mẫu theo bảng (đã đối chiếu bằng COUNT(*))",
            ["Bảng", "Số dòng", "Bảng", "Số dòng"], merged,
            [3.9, 1.6, 3.9, 1.6], size=10, center_cols=(1, 3))


def chapter3(R):
    R.h1("3. Hiện thực thủ tục, trigger và hàm")
    lbl = R.label("Bảng", "3")
    R.p(f"Chương này trình bày bảy nhóm đối tượng ở phần 2 của spec. {lbl} tóm tắt vị trí, mục đích và nơi ứng "
        "dụng gọi từng đối tượng. Mọi lỗi nghiệp vụ được phát bằng `SIGNAL SQLSTATE '45000'`; MySQL trả về mã "
        "lỗi 1644 kèm thông báo, backend chuyển thành HTTP 400 với nguyên văn thông báo.")
    R.table(lbl, "Các đối tượng SQL của phần 2",
            ["Yêu cầu", "Đối tượng", "Tệp", "Ứng dụng gọi"],
            [
                ["2.1", "`sp_ThemPhim`, `sp_SuaPhim`, `sp_XoaPhim`", "`03_procedures_movie.sql`", "Màn hình Quản lý phim"],
                ["2.2.1", "`trg_PriceRule_BeforeInsert_Overlap`, `trg_PriceRule_BeforeUpdate_Overlap`",
                 "`05_triggers_price_rule.sql`", "Không (không có màn hình sửa giá)"],
                ["2.2.2", "`trg_ScreeningRoom_BeforeInsert_SucChua`, `trg_Seat_AfterInsert_SucChua`, "
                          "`trg_Seat_AfterDelete_SucChua`, `trg_Seat_AfterUpdate_SucChua`",
                 "`04_triggers_room_capacity.sql`", "Gián tiếp: `SucChua` dùng trong thống kê"],
                ["2.3", "`sp_SearchMovies`", "`07_procedure_search_movies.sql`", "Quản lý phim, Tra cứu suất chiếu"],
                ["2.3", "`sp_ThongKeLapDayGhe`", "`08_procedure_occupancy_stats.sql`", "Thống kê lấp đầy"],
                ["2.4", "`fn_GiaVeApDung`", "`06_function_ticket_price.sql`", "Chi tiết suất chiếu (bảng giá)"],
                ["2.4", "`fn_AvailablePoints`", "`09_function_available_points.sql`", "Không được gọi"],
            ], [1.3, 5.5, 5.6, 3.6], size=10)

    # ---------------- 3.1 ----------------
    R.h2("3.1. Thủ tục thêm, sửa và xóa dữ liệu")
    R.p("Bảng `MOVIE` được chọn cho yêu cầu 2.1 vì phim liên kết N:M với thể loại, có thuộc tính đa trị diễn "
        "viên và bị tham chiếu bởi `SHOWTIME` và `REVIEW`. Một thao tác nghiệp vụ trên phim vì vậy phải ghi đồng "
        "thời vào `MOVIE`, `MOVIE_GENRE` và `MOVIE_ACTOR`. Ba thủ tục nhận danh sách thể loại và diễn viên dưới "
        "dạng mảng JSON (ví dụ `'[1,3]'` và `'[\"Trần Nghĩa\",\"Trúc Anh\"]'`) và tách thành tập dòng bằng "
        "`JSON_TABLE`, nhờ đó toàn bộ thao tác nằm trong một lời gọi và một giao dịch.")
    R.p("Cả ba thủ tục khai báo `EXIT HANDLER FOR SQLEXCEPTION` gồm `ROLLBACK` và `RESIGNAL`. Khi một kiểm tra "
        "phát `SIGNAL` hoặc khi lệnh ghi vi phạm ràng buộc của bảng, giao dịch được hoàn tác và lỗi gốc (mã lỗi, "
        "thông báo) được chuyển nguyên vẹn cho nơi gọi. Trong `sp_ThemPhim`, mọi kiểm tra, kể cả kiểm tra trùng "
        "phim và thể loại tồn tại, chạy trước `START TRANSACTION`. Trong `sp_SuaPhim` và `sp_XoaPhim`, các kiểm "
        "tra phụ thuộc dòng phim chạy sau khi khóa dòng đó bằng `SELECT ... FOR UPDATE`.")
    R.h3("Thủ tục sp_ThemPhim và sp_SuaPhim")
    lbl = R.label("Bảng", "3")
    R.p(f"{lbl} liệt kê các điều kiện được kiểm tra và thông báo lỗi tương ứng. Thông báo chỉ rõ trường sai để "
        "giao diện tô đỏ đúng ô nhập. `sp_ThemPhim` thay giá trị NULL của độ tuổi và trạng thái bằng giá trị "
        "mặc định `P` và `SAP_CHIEU`, rồi trả mã phim mới qua tham số `OUT p_MaPhim`. `sp_SuaPhim` hiểu NULL theo "
        "nghĩa “giữ nguyên” cho độ tuổi, trạng thái, danh sách thể loại và danh sách diễn viên; khi danh sách "
        "khác NULL, danh sách cũ được thay thế toàn bộ.")
    R.table(lbl, "Kiểm tra dữ liệu trong sp_ThemPhim và sp_SuaPhim",
            ["Điều kiện từ chối", "Thông báo lỗi", "Thêm", "Sửa"],
            [
                ["Tên phim NULL hoặc chỉ có khoảng trắng", "Tên phim không được để trống", "✓", "✓"],
                ["Thời lượng NULL hoặc ≤ 0", "Thời lượng phim phải lớn hơn 0", "✓", "✓"],
                ["Ngày khởi chiếu NULL", "Ngày khởi chiếu không được để trống", "✓", "✓"],
                ["Ngôn ngữ NULL hoặc rỗng", "Ngôn ngữ không được để trống", "✓", "✓"],
                ["Độ tuổi ngoài P, K, T13, T16, T18", "Giới hạn độ tuổi phải là P, K, T13, T16 hoặc T18", "✓", "✓"],
                ["Trạng thái ngoài miền", "Trạng thái chiếu phải là SAP_CHIEU, DANG_CHIEU hoặc NGUNG_CHIEU", "✓", "✓"],
                ["Trùng (tên, ngày khởi chiếu) với phim khác", "Phim đã tồn tại (trùng tên và ngày khởi chiếu) / "
                 "Đã có phim khác trùng tên và ngày khởi chiếu", "✓", "✓"],
                ["Danh sách thể loại không phải mảng hoặc rỗng", "Phim phải thuộc ít nhất một thể loại", "✓", "✓ (nếu khác NULL)"],
                ["Có mã thể loại không tồn tại", "Có thể loại không tồn tại trong bảng GENRE", "✓", "✓"],
                ["Danh sách diễn viên không phải mảng; tên dài hơn 100 ký tự",
                 "Danh sách diễn viên phải là mảng JSON / Tên diễn viên dài quá 100 ký tự", "✓", "✓"],
                ["Mã phim không tồn tại", "Phim không tồn tại", "", "✓"],
                ["Đổi thời lượng khi phim còn suất `MO_BAN`", "Không đổi thời lượng khi phim còn suất chiếu đang mở bán", "", "✓"],
            ], [5.2, 7.0, 1.4, 2.4], size=10, center_cols=(2, 3))
    R.p("Việc kiểm tra thể loại tồn tại dùng một truy vấn duy nhất: kết nối trái tập mã từ `JSON_TABLE` với "
        "`GENRE` và so sánh số mã phân biệt ở hai phía. Mã trùng lặp trong danh sách không gây lỗi và được loại "
        "khi chèn bằng `SELECT DISTINCT`.")
    R.code("""SELECT COUNT(DISTINCT jt.id), COUNT(DISTINCT g.MaTheLoai)
  INTO v_SoTheLoai, v_SoTheLoaiHL
  FROM JSON_TABLE(p_DsTheLoai, '$[*]' COLUMNS (id INT PATH '$')) AS jt
  LEFT JOIN GENRE g ON g.MaTheLoai = jt.id;

IF v_SoTheLoai <> v_SoTheLoaiHL THEN
    SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Có thể loại không tồn tại trong bảng GENRE';
END IF;""")
    R.p("Trong `sp_SuaPhim`, dòng phim được đọc bằng `SELECT ... FOR UPDATE` trong giao dịch để hai phiên không "
        "cùng sửa hoặc vừa sửa vừa xóa một phim. Quy tắc cấm đổi thời lượng xuất phát từ RB1: giờ kết thúc suất "
        "được suy ra từ giờ bắt đầu và thời lượng phim, nên kéo dài thời lượng khi phim còn suất mở bán có thể "
        "làm hai suất liền kề trong cùng phòng chồng lấn. Kiểm tra trùng tên loại trừ chính phim đang sửa. Bảng "
        "`MOVIE` không có ràng buộc `UNIQUE(TenPhim, NgayKhoiChieu)`, nên kiểm tra trùng chỉ dựa vào `EXISTS`; "
        "suy từ mã nguồn, hai phiên cùng thêm một phim vào cùng thời điểm có thể cùng vượt qua kiểm tra này. "
        "Trường hợp này chưa được kiểm thử.")
    R.code("""SELECT ThoiLuong INTO v_ThoiLuongCu
  FROM MOVIE WHERE MaPhim = p_MaPhim FOR UPDATE;
...
IF p_ThoiLuong <> v_ThoiLuongCu
   AND EXISTS (SELECT 1 FROM SHOWTIME
               WHERE MaPhim = p_MaPhim AND TrangThai = 'MO_BAN') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT =
        'Không đổi thời lượng khi phim còn suất chiếu đang mở bán';
END IF;""")
    R.h3("Thủ tục sp_XoaPhim")
    R.p("Mục đích của thao tác xóa là loại bỏ phim được nhập nhầm hoặc phim chưa từng được xếp lịch, ví dụ phim "
        "mẫu số 8 ở trạng thái `SAP_CHIEU`. Phim đã vận hành thì không xóa mà chuyển trạng thái sang "
        "`NGUNG_CHIEU` bằng `sp_SuaPhim`, để giữ lịch sử suất chiếu, đơn và vé. Thủ tục từ chối xóa trong ba "
        "trường hợp: phim không tồn tại; phim có bất kỳ suất chiếu nào, kể cả suất đã hủy; phim đã có đánh giá. "
        "Trường hợp thứ ba cần kiểm tra tường minh vì khóa ngoại của `REVIEW` dùng `ON DELETE CASCADE`: nếu "
        "không chặn, xóa phim sẽ xóa luôn đánh giá của khách mà không có thông báo. Trường hợp thứ hai cũng sẽ "
        "bị khóa ngoại `RESTRICT` của `SHOWTIME` chặn với mã lỗi 1451, nhưng kiểm tra trong thủ tục cho thông "
        "báo nghiệp vụ và gợi ý cách xử lý. Dòng phim được khóa bằng `FOR UPDATE` trước khi kiểm tra; theo cơ "
        "chế kiểm tra khóa ngoại của InnoDB, một phiên khác chèn suất chiếu mới cho phim này phải chờ đến khi "
        "giao dịch xóa kết thúc.")
    R.code("""IF EXISTS (SELECT 1 FROM SHOWTIME WHERE MaPhim = p_MaPhim) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT =
        'Phim đã có suất chiếu, không thể xóa. Hãy đổi trạng thái thành NGUNG_CHIEU';
END IF;
IF EXISTS (SELECT 1 FROM REVIEW WHERE MaPhim = p_MaPhim) THEN
    SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Phim đã có đánh giá của khách hàng, không thể xóa';
END IF;
DELETE FROM MOVIE_GENRE WHERE MaPhim = p_MaPhim;
DELETE FROM MOVIE_ACTOR WHERE MaPhim = p_MaPhim;
DELETE FROM MOVIE       WHERE MaPhim = p_MaPhim;""")
    lbl = R.label("Bảng", "3")
    R.p(f"{lbl} nêu các câu lệnh minh họa và kết quả thực thi trên dữ liệu mẫu, chạy theo thứ tự từ trên xuống. "
        "Ngoài ra, cả 82 ca của nhóm PROCEDURE trong `tests/test_cgv.sql` đều đạt (mục 5.1).")
    R.table(lbl, "Câu lệnh minh họa thủ tục quản lý phim và kết quả thực thi",
            ["Câu lệnh", "Kết quả thực tế"],
            [
                ["`CALL sp_ThemPhim('Phim thử nghiệm', 120, '2026-12-01', 'Tiếng Việt', NULL, NULL, NULL, 'T13', "
                 "'SAP_CHIEU', NULL, '[1,2]', '[\"Diễn viên A\"]', @ma)`",
                 "Thành công; `@ma` = 9; phim 9 có 2 dòng `MOVIE_GENRE` và 1 dòng `MOVIE_ACTOR`"],
                ["`CALL sp_ThemPhim('X', 90, '2026-12-01', 'Tiếng Việt', NULL, NULL, NULL, 'P', 'SAP_CHIEU', NULL, "
                 "'[999]', NULL, @x)`", "Lỗi 1644: Có thể loại không tồn tại trong bảng GENRE"],
                ["`CALL sp_ThemPhim('Inception', 148, '2026-10-24', ...)`",
                 "Lỗi 1644: Phim đã tồn tại (trùng tên và ngày khởi chiếu)"],
                ["`CALL sp_SuaPhim(4, 'Spirited Away', 130, ...)` (phim 4 có suất 4 `MO_BAN`)",
                 "Lỗi 1644: Không đổi thời lượng khi phim còn suất chiếu đang mở bán"],
                ["`CALL sp_XoaPhim(1)`", "Lỗi 1644: Phim đã có suất chiếu, không thể xóa..."],
                ["`CALL sp_XoaPhim(8)`", "Thành công; đếm lại phim 8 trong `MOVIE`, `MOVIE_GENRE`, `MOVIE_ACTOR` đều bằng 0"],
            ], [9.5, 6.5], size=10)

    # ---------------- 3.2 ----------------
    R.h2("3.2. Trigger")
    R.h3("Trigger kiểm tra ràng buộc RB15 trên PRICE_RULE")
    R.p("RB15 yêu cầu hai quy tắc giá có cùng tổ hợp điều kiện áp dụng `(MaLoaiVe, MaLoaiGhe, DinhDangChieu, "
        "KhungGio)` không có khoảng hiệu lực giao nhau, kể cả khi cùng mức giá. Với quy ước khoảng nửa mở "
        "`[HieuLucTu, HieuLucDen)`, hai quy tắc A và B giao nhau khi và chỉ khi `A.HieuLucTu < B.HieuLucDen` và "
        "`A.HieuLucDen > B.HieuLucTu`; dùng dấu so sánh chặt nên hai khoảng tiếp giáp được phép. Ràng buộc này "
        "so sánh một dòng với các dòng khác của cùng bảng nên không biểu diễn được bằng `CHECK`, và `UNIQUE` chỉ "
        "so sánh bằng nhau chứ không so sánh khoảng. Vế “đầu nhỏ hơn cuối” trên từng dòng đã có ở `CHECK "
        "chk_price_hieuluc`.")
    lbl = R.label("Bảng", "3")
    R.p(f"{lbl} xác định các thao tác DML có thể vi phạm RB15 và cách xử lý.")
    R.table(lbl, "Thao tác DML ảnh hưởng đến RB15",
            ["Thao tác", "Khả năng vi phạm", "Xử lý"],
            [
                ["`INSERT`", "Khoảng mới giao với quy tắc đã có, hoặc các dòng mới trong cùng câu lệnh giao nhau",
                 "`trg_PriceRule_BeforeInsert_Overlap`"],
                ["`UPDATE` khoảng hiệu lực hoặc một trong bốn điều kiện", "Dòng sau khi sửa giao với quy tắc khác",
                 "`trg_PriceRule_BeforeUpdate_Overlap`, loại trừ chính dòng đang sửa theo `OLD.MaQuyTac`"],
                ["`UPDATE` chỉ `MucGia`", "Không tạo khoảng mới", "Trigger chạy nhưng không tự so với chính nó"],
                ["`DELETE`", "Chỉ bỏ một khoảng, không tạo giao nhau", "Không cần trigger"],
            ], [4.0, 6.0, 6.0], size=10)
    R.p("Cả hai trigger là `BEFORE ... FOR EACH ROW` và chỉ tìm quy tắc giao nhau bằng `EXISTS` khi "
        "`HieuLucTu < HieuLucDen`. Khoảng rỗng hoặc ngược được để cho `chk_price_hieuluc` báo lỗi 3819, nên không "
        "bị báo nhầm là chồng lấn và trigger không lặp lại ràng buộc đã có trong câu lệnh tạo bảng. Trigger "
        "`UPDATE` loại trừ dòng theo `OLD.MaQuyTac` thay vì `NEW.MaQuyTac` để vẫn đúng khi câu lệnh sửa cả khóa "
        "chính. Khi một câu `INSERT` chèn nhiều dòng, trigger của dòng sau thấy các dòng trước đã chèn trong "
        "cùng câu lệnh; nếu có giao nhau, cả câu lệnh bị hoàn tác.")
    R.code("""CREATE TRIGGER trg_PriceRule_BeforeUpdate_Overlap
BEFORE UPDATE ON PRICE_RULE
FOR EACH ROW
BEGIN
    IF NEW.HieuLucTu < NEW.HieuLucDen THEN
        IF EXISTS (SELECT 1 FROM PRICE_RULE pr
                    WHERE pr.MaQuyTac <> OLD.MaQuyTac
                      AND pr.MaLoaiVe      = NEW.MaLoaiVe
                      AND pr.MaLoaiGhe     = NEW.MaLoaiGhe
                      AND pr.DinhDangChieu = NEW.DinhDangChieu
                      AND pr.KhungGio      = NEW.KhungGio
                      AND pr.HieuLucTu  < NEW.HieuLucDen
                      AND pr.HieuLucDen > NEW.HieuLucTu) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT =
                'RB15: Quy tac gia bi chong lan trong cung dieu kien ap dung';
        END IF;
    END IF;
END""")
    lbl = R.label("Bảng", "3")
    R.p(f"{lbl} trích một số ca từ `tests/results/price_rule_mysql8.json` (MySQL 8.0.46, chạy ngày 06/12/2026). Bộ "
        "kiểm thử dùng loại ghế, loại vé riêng và hoàn tác dữ liệu sau khi chạy.")
    R.table(lbl, "Kết quả thực thi trigger RB15 đã ghi nhận",
            ["Ca", "Nội dung", "Kết quả thực tế"],
            [
                ["T02", "Chèn quy tắc trùng hoàn toàn, cùng giá", "Lỗi 1644 “RB15: Quy tac gia bi chong lan…”"],
                ["T07, T08", "Chèn quy tắc tiếp giáp trước, sau", "Thành công"],
                ["T09–T12", "Trùng thời gian nhưng khác loại ghế, loại vé, định dạng hoặc khung giờ", "Thành công"],
                ["T13–T17", "UPDATE khoảng hoặc một điều kiện làm phát sinh giao nhau", "Lỗi 1644 RB15"],
                ["T18", "UPDATE chỉ mức giá", "Thành công"],
                ["T22, T26", "INSERT, UPDATE khoảng rỗng", "Lỗi 3819 của `chk_price_hieuluc`, không báo nhầm RB15"],
                ["T28, T29", "INSERT nhiều dòng, một dòng giao nhau", "Lỗi 1644; không dòng nào được lưu"],
                ["T39, T40", "Giao nhau một giây; cách nhau một giây", "Lỗi 1644; thành công"],
                ["T41", "Hai dòng mới trong cùng câu lệnh tự giao nhau", "Lỗi 1644"],
                ["RACE UPDATE, REPEATABLE READ", "Hai phiên cùng UPDATE hai khoảng rời nhau thành cùng khoảng",
                 "Phiên B chờ A, sau đó bị từ chối: PASS"],
                ["RACE UPDATE, READ COMMITTED", "Như trên, mức cô lập READ COMMITTED",
                 "Cả hai phiên commit, còn 1 cặp chồng lấn: FAIL"],
            ], [3.6, 7.2, 5.2], size=10)
    R.p("Ca FAIL cho thấy giới hạn của cách kiểm tra bằng `EXISTS`: ở mức `READ COMMITTED`, mỗi phiên chỉ thấy "
        "dữ liệu đã commit, nên hai phiên cùng sửa hai dòng khác nhau thành cùng khoảng đều không thấy xung đột. "
        "Năm lịch còn lại đều đạt: ba lịch ở mức mặc định `REPEATABLE READ` và hai lịch `INSERT` ở mức "
        "`READ COMMITTED`, trong đó phiên thứ hai phải chờ phiên thứ nhất rồi bị từ chối. Kết quả này không "
        "chứng minh mọi lịch đều an toàn. Bảo đảm RB15 khi có nhiều người cùng sửa giá cần một giao thức tuần tự "
        "hóa các thao tác ghi, hiện chưa được hiện thực.")

    R.h3("Trigger tính thuộc tính dẫn xuất SucChua")
    R.p("Ở BTL1, sức chứa phòng chiếu là thuộc tính dẫn xuất từ số ghế của phòng. Lược đồ hiện thực lưu giá trị "
        "này ở `SCREENING_ROOM.SucChua` vì thủ tục thống kê lấp đầy dùng nó làm mẫu số cho mỗi suất chiếu. Bất "
        "biến cần duy trì là `SucChua` bằng số dòng `SEAT` có cùng `(MaRap, SoPhong)`. Giá trị thay đổi khi chèn "
        "phòng, chèn ghế, xóa ghế, hoặc sửa `MaRap`, `SoPhong` của ghế (chuyển ghế sang phòng khác). Sửa loại ghế "
        "hay ký hiệu ghế trong cùng phòng không làm thay đổi giá trị.")
    lbl = R.label("Bảng", "3")
    R.table(lbl, "Trigger duy trì SucChua",
            ["Trigger", "Sự kiện", "Xử lý"],
            [
                ["`trg_ScreeningRoom_BeforeInsert_SucChua`", "BEFORE INSERT ON `SCREENING_ROOM`",
                 "Đếm ghế của phòng mới và gán `NEW.SucChua`; giá trị do người dùng truyền vào bị bỏ qua"],
                ["`trg_Seat_AfterInsert_SucChua`", "AFTER INSERT ON `SEAT`", "Đếm lại ghế của phòng `NEW` và cập nhật"],
                ["`trg_Seat_AfterDelete_SucChua`", "AFTER DELETE ON `SEAT`", "Đếm lại ghế của phòng `OLD` và cập nhật"],
                ["`trg_Seat_AfterUpdate_SucChua`", "AFTER UPDATE ON `SEAT`",
                 "Nếu `MaRap` hoặc `SoPhong` đổi: đếm lại và cập nhật cả phòng `OLD` và phòng `NEW`"],
            ], [5.4, 4.2, 6.4], size=10)
    R.p("Mỗi trigger đếm lại toàn bộ ghế của phòng bằng con trỏ và vòng `WHILE` thay vì cộng hoặc trừ một. Cách "
        "đếm lại cho kết quả đúng với câu lệnh tác động nhiều dòng và với câu lệnh hoán đổi ghế giữa hai phòng, "
        "vì mỗi lần trigger chạy đều đọc trạng thái hiện tại của bảng `SEAT`. Trigger chèn phòng thực tế luôn "
        "gán 0, do khóa ngoại `fk_seat_room` không cho phép tồn tại ghế trước phòng; tác dụng của nó là không "
        "cho phía gọi tự đặt một sức chứa tùy ý. Spec yêu cầu thuộc tính dẫn xuất được dùng ở nơi khác phải được "
        "tính trước: `sp_ThongKeLapDayGhe` đọc `SucChua`, và cuối tệp 04 có câu `UPDATE` đồng bộ sức chứa cho dữ "
        "liệu mẫu đã nạp trước khi trigger tồn tại.")
    R.code("""DECLARE cur_Ghe CURSOR FOR
    SELECT KyHieuHang, SoGhe FROM SEAT
     WHERE MaRap = NEW.MaRap AND SoPhong = NEW.SoPhong;
DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_Done = 1;

OPEN cur_Ghe;
FETCH cur_Ghe INTO v_KyHieuHang, v_SoGhe;
WHILE v_Done = 0 DO
    SET v_DemGhe = v_DemGhe + 1;
    FETCH cur_Ghe INTO v_KyHieuHang, v_SoGhe;
END WHILE;
CLOSE cur_Ghe;

UPDATE SCREENING_ROOM SET SucChua = v_DemGhe
 WHERE MaRap = NEW.MaRap AND SoPhong = NEW.SoPhong;""")
    R.p("Có ba trường hợp biên cần lưu ý. Thứ nhất, MySQL không kích hoạt trigger cho các dòng bị xóa theo "
        "`ON DELETE CASCADE`; khi xóa phòng, ghế bị xóa theo nhưng phòng cũng không còn nên không phát sinh giá "
        "trị sai. Thứ hai, câu `UPDATE SCREENING_ROOM SET SucChua = ...` trực tiếp không bị chặn, nên giá trị có "
        "thể bị ghi đè sai. Thứ ba, chèn n ghế vào một phòng trong một câu lệnh làm trigger đếm lại n lần; chi phí "
        "này chưa được đo. Bộ kiểm thử T01–T31 trong `tests/test_cgv.sql` bao phủ các trường hợp chèn, sửa, xóa "
        "nhiều dòng, chuyển ghế giữa phòng và giữa rạp; cả 31 ca đều đạt.")
    R.p("Câu lệnh minh họa trên dữ liệu mẫu; giá trị trong chú thích là kết quả thực thi. Phòng 1 của rạp 3 có "
        "24 ghế sau khi nạp tệp 04.")
    R.code("""INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe)
VALUES (3, 1, 'E', 1, 1), (3, 1, 'E', 2, 1);
SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 3 AND SoPhong = 1;  -- 26
DELETE FROM SEAT WHERE MaRap = 3 AND SoPhong = 1 AND KyHieuHang = 'E';
SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 3 AND SoPhong = 1;  -- 24
INSERT INTO SCREENING_ROOM (MaRap, SoPhong, LoaiPhong, SucChua)
VALUES (3, 2, 'THUONG', 500);
SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 3 AND SoPhong = 2;  -- 0""")

    # ---------------- 3.3 ----------------
    R.h2("3.3. Thủ tục truy vấn dữ liệu")
    R.h3("Thủ tục sp_SearchMovies")
    R.p("Thủ tục trả về danh sách phim theo bốn tiêu chí tùy chọn: một phần tên phim, mã thể loại, mã rạp và ngày "
        "chiếu. Tham số NULL nghĩa là không lọc theo tiêu chí đó; từ khóa rỗng cũng được xem là NULL. Truy vấn "
        "liên kết `MOVIE`, `MOVIE_GENRE`, `GENRE`, gom các thể loại của phim thành một chuỗi bằng `GROUP_CONCAT` "
        "và sắp xếp theo ngày khởi chiếu giảm dần, sau đó theo tên. Mỗi dòng kết quả có `MaPhim`, nên màn hình "
        "danh sách gọi được `sp_SuaPhim` và `sp_XoaPhim` cho dòng đã chọn.")
    R.p("Hai bộ lọc dùng `EXISTS` thay vì điều kiện trên bảng đã kết nối. Lọc thể loại bằng `EXISTS` giữ đủ các "
        "thể loại của phim trong cột `TheLoai`; nếu đặt điều kiện `g.MaTheLoai = p_MaTheLoai` ở `WHERE`, chuỗi "
        "thể loại chỉ còn thể loại được chọn. Lọc theo rạp và ngày bằng `EXISTS` trên `SHOWTIME` chỉ chọn suất "
        "`MO_BAN`; khi không chọn rạp và ngày, phim chưa có suất chiếu vẫn xuất hiện. Collation "
        "`utf8mb4_unicode_ci` không phân biệt hoa thường và dấu, nên từ khóa `mat biec` khớp với “Mắt Biếc”.")
    R.code("""WHERE (NULLIF(TRIM(p_TuKhoa), '') IS NULL
       OR m.TenPhim LIKE CONCAT('%', TRIM(p_TuKhoa), '%'))
  AND (p_MaTheLoai IS NULL
       OR EXISTS (SELECT 1 FROM MOVIE_GENRE x
                   WHERE x.MaPhim = m.MaPhim AND x.MaTheLoai = p_MaTheLoai))
  AND ((p_MaRap IS NULL AND p_Ngay IS NULL)
       OR EXISTS (SELECT 1 FROM SHOWTIME st
                   WHERE st.MaPhim = m.MaPhim AND st.TrangThai = 'MO_BAN'
                     AND (p_MaRap IS NULL OR st.MaRap = p_MaRap)
                     AND (p_Ngay  IS NULL OR DATE(st.GioBatDau) = p_Ngay)))
GROUP BY m.MaPhim, m.TenPhim, m.ThoiLuong, m.GioiHanDoTuoi, m.NgonNgu,
         m.NgayKhoiChieu, m.TrangThaiChieu, m.DaoDien
ORDER BY m.NgayKhoiChieu DESC, m.TenPhim;""")
    R.p("Kết nối trong với `MOVIE_GENRE` loại khỏi kết quả phim không có thể loại nào; điều này nhất quán với "
        "quy tắc của `sp_ThemPhim` nhưng phim được chèn trực tiếp vào bảng mà thiếu thể loại sẽ không hiển thị. "
        "Ký tự `%` và `_` trong từ khóa được hiểu là ký tự đại diện của `LIKE`.")
    lbl = R.label("Bảng", "3")
    R.table(lbl, "Câu lệnh minh họa sp_SearchMovies và kết quả thực thi",
            ["Câu lệnh", "Kết quả thực tế"],
            [
                ["`CALL sp_SearchMovies(NULL, NULL, NULL, NULL)`",
                 "8 phim, thứ tự: Hành Tinh Cát Đỏ, Avatar: The Way of Water, Mắt Biếc, Spirited Away, Dune: Part Two, "
                 "Inception, Interstellar, Parasite"],
                ["`CALL sp_SearchMovies('mat biec', NULL, NULL, NULL)`", "1 dòng: Mắt Biếc, thể loại “Tâm lý, Tình cảm”"],
                ["`CALL sp_SearchMovies(NULL, 2, NULL, NULL)`",
                 "5 phim thể loại Khoa học viễn tưởng: Hành Tinh Cát Đỏ, Avatar, Dune: Part Two, Inception, Interstellar"],
                ["`CALL sp_SearchMovies(NULL, NULL, 1, '2026-11-07')`", "3 phim có suất mở bán tại rạp 1 ngày 07/11: "
                 "Mắt Biếc, Spirited Away, Dune: Part Two"],
                ["`CALL sp_SearchMovies(NULL, NULL, 2, '2026-11-09')`", "Rỗng: suất 9 ngày 09/11 tại rạp 2 đã bị hủy"],
            ], [7.0, 9.0], size=10)

    R.h3("Thủ tục sp_ThongKeLapDayGhe")
    R.p("Thủ tục tính tỷ lệ lấp đầy của từng suất chiếu không bị hủy, phục vụ báo cáo “tỷ lệ lấp đầy ghế” mà BTL1 "
        "nêu trong chức năng của quản trị viên. Truy vấn liên kết năm bảng `SHOWTIME`, `MOVIE`, "
        "`SCREENING_ROOM`, `CINEMA`, `SHOWTIME_SEAT` và nhóm theo suất chiếu. Số ghế đã bán là số ghế "
        "`DA_DAT`; số ghế đang giữ chỉ đếm ghế `DANG_GIU` có hạn giữ sau mốc xét `p_ThoiDiemXet`, phù hợp RB7 "
        "khi chưa có tác vụ giải phóng ghế. Tỷ lệ bằng tổng hai số trên chia cho `SucChua`. Biểu thức boolean "
        "trong `SUM` được MySQL tính là 0 hoặc 1, nên một lượt quét `SHOWTIME_SEAT` cho cả hai số đếm.")
    R.code("""SUM(ss.TrangThaiGhe = 'DA_DAT') AS SoGheDaBan,
SUM(ss.TrangThaiGhe = 'DANG_GIU'
    AND ss.ThoiDiemHetHanGiu > v_Moc) AS SoGheDangGiu,
ROUND(100 * (SUM(ss.TrangThaiGhe = 'DA_DAT')
           + SUM(ss.TrangThaiGhe = 'DANG_GIU'
                 AND ss.ThoiDiemHetHanGiu > v_Moc))
      / NULLIF(r.SucChua, 0), 2) AS TyLeLapDay
...
WHERE st.TrangThai <> 'HUY'
  AND (p_Nam    IS NULL OR YEAR(st.GioBatDau)  = p_Nam)
  AND (p_Thang  IS NULL OR MONTH(st.GioBatDau) = p_Thang)
  AND (p_MaPhim IS NULL OR st.MaPhim = p_MaPhim)
GROUP BY st.MaSuatChieu, m.MaPhim, m.TenPhim, c.Ten, st.SoPhong, r.LoaiPhong,
         st.GioBatDau, st.DinhDangChieu, st.TrangThai, r.SucChua
HAVING TyLeLapDay >= COALESCE(p_TyLeToiThieu, 0)
ORDER BY TyLeLapDay DESC, st.GioBatDau;""")
    R.p("Năm tham số đều tùy chọn. Trước khi truy vấn, thủ tục kiểm tra tháng trong khoảng 1–12, có tháng thì "
        "phải có năm, năm trong khoảng 2000–2100, ngưỡng tỷ lệ trong khoảng 0–100 và mã phim tồn tại; vi phạm "
        "được báo bằng thông báo riêng. Ngưỡng tỷ lệ là tham số của mệnh đề `HAVING`. Khi `p_ThoiDiemXet` là "
        "NULL, mốc xét là `NOW()` nên kết quả phụ thuộc thời điểm chạy; giao diện truyền mốc cố định "
        "`2026-11-06 10:25:00` của dữ liệu mẫu. Phòng có `SucChua = 0` cho tỷ lệ NULL và bị loại bởi `HAVING`.")
    lbl = R.label("Bảng", "3")
    R.p(f"{lbl} là kết quả thực thi của `CALL sp_ThongKeLapDayGhe(11, 2026, NULL, NULL, '2026-11-06 10:25:00')`; "
        "kết quả trùng với giá trị tính tay từ dữ liệu mẫu, với sức chứa 24 ghế mỗi phòng. Suất 9 bị hủy nên "
        "không xuất hiện. Hai ghế của đơn 6 ở suất 6 có hạn giữ 10:30, sau mốc xét, nên được đếm là đang giữ. "
        "Với ngưỡng 10, còn suất 2, 1 và 7. Lời gọi `CALL sp_ThongKeLapDayGhe(NULL, NULL, NULL, 5, NULL)` ngày "
        "06/12/2026 trả về suất 2, 1, 7, 3, 4, 8: hai ghế giữ của suất 6 đã quá hạn so với `NOW()` nên tỷ lệ của "
        "suất này bằng 0 và bị `HAVING` loại.")
    R.table(lbl, "Kết quả thực thi sp_ThongKeLapDayGhe cho tháng 11/2026",
            ["Suất", "Phim", "Rạp – phòng", "Giờ bắt đầu", "Đã bán", "Đang giữ", "Tỷ lệ (%)"],
            [
                ["2", "Parasite", "Vincom Đồng Khởi – 1", "02/11 18:00", "5", "0", "20,83"],
                ["1", "Interstellar", "Vincom Đồng Khởi – 2 (IMAX)", "01/11 19:00", "4", "0", "16,67"],
                ["7", "Avatar: The Way of Water", "Aeon Tân Phú – 1", "08/11 18:30", "3", "0", "12,50"],
                ["3", "Dune: Part Two", "Aeon Tân Phú – 2 (4DX)", "03/11 20:00", "2", "0", "8,33"],
                ["4", "Spirited Away", "Vincom Đồng Khởi – 1", "07/11 09:30", "2", "0", "8,33"],
                ["6", "Dune: Part Two", "Vincom Đồng Khởi – 2 (IMAX)", "07/11 19:00", "0", "2", "8,33"],
                ["8", "Inception", "Vincom Bà Triệu – 1", "08/11 20:00", "2", "0", "8,33"],
                ["5", "Mắt Biếc", "Vincom Đồng Khởi – 1", "07/11 12:30", "0", "0", "0,00"],
            ], [1.2, 3.8, 4.6, 2.4, 1.4, 1.5, 1.6], size=10, center_cols=(0, 3, 4, 5, 6))
    lbl = R.label("Bảng", "3")
    R.p(f"{lbl} đối chiếu hai thủ tục với các tiêu chí của yêu cầu 2.3. Có một điểm cần lưu ý: spec yêu cầu thủ "
        "tục “chỉ chứa các câu truy vấn để hiển thị dữ liệu”, trong khi `sp_ThongKeLapDayGhe` có thêm các lệnh "
        "`IF ... SIGNAL` kiểm tra tham số. Các lệnh này không ghi dữ liệu.")
    R.table(lbl, "Đối chiếu yêu cầu 2.3",
            ["Tiêu chí", "sp_SearchMovies", "sp_ThongKeLapDayGhe"],
            [
                ["Truy vấn từ 2 bảng trở lên", "4 bảng: MOVIE, MOVIE_GENRE, GENRE, SHOWTIME (trong EXISTS)",
                 "5 bảng: SHOWTIME, MOVIE, SCREENING_ROOM, CINEMA, SHOWTIME_SEAT"],
                ["WHERE với tham số đầu vào", "Có (4 tham số)", "Có (tháng, năm, mã phim)"],
                ["ORDER BY", "Có", "Có"],
                ["Hàm tổng hợp, GROUP BY", "Có (`GROUP_CONCAT`, nhóm theo phim)", "Có (`SUM`, nhóm theo suất)"],
                ["HAVING với tham số", "Không (không bắt buộc với thủ tục 1)", "Có (`p_TyLeToiThieu`)"],
                ["Liên quan đến bảng của 2.1", "Có, đọc `MOVIE`", "Có, đọc `MOVIE` và lọc theo `MaPhim`"],
                ["Được ứng dụng gọi", "Màn hình Quản lý phim và Tra cứu suất chiếu", "Màn hình Thống kê"],
            ], [4.0, 6.0, 6.0], size=10)

    # ---------------- 3.4 ----------------
    R.h2("3.4. Hàm tính toán")
    R.h3("Hàm fn_GiaVeApDung")
    R.p("Hàm trả về giá vé áp dụng (`DECIMAL(12,0)`, cùng kiểu với `PRICE_RULE.MucGia`) cho một suất chiếu, một "
        "loại ghế và một loại vé, trước khi trừ voucher và điểm. Định dạng chiếu được lấy từ suất; khung giờ và "
        "thời điểm xét hiệu lực được suy ra từ `SHOWTIME.GioBatDau`. BTL1 chưa xác định mốc chia khung giờ và việc "
        "xét hiệu lực theo giờ đặt vé hay giờ chiếu, nên hàm dùng hai quy ước của nhóm: sáng `[00:00, 12:00)`, "
        "chiều `[12:00, 18:00)`, tối `[18:00, 24:00)`; hiệu lực xét tại giờ bắt đầu suất. Nhờ quy ước thứ hai, "
        "kết quả không phụ thuộc `NOW()` và hàm tra được giá của suất đã chiếu.")
    R.p("Thuật toán gồm năm bước. Hàm dùng `IF` từ chối tham số NULL hoặc không dương; đọc giờ bắt đầu và định "
        "dạng của suất, báo lỗi nếu suất không tồn tại; kiểm tra loại ghế và loại vé tồn tại; dùng `IF/ELSEIF` "
        "suy ra khung giờ; cuối cùng mở con trỏ trên các quy tắc khớp cả bốn điều kiện và hiệu lực, đọc bằng "
        "`LOOP/FETCH`. Không có dòng nào thì báo thiếu giá. Khi đọc được dòng thứ hai, hàm đóng con trỏ và báo lỗi "
        "dữ liệu mơ hồ thay vì chọn tùy ý bằng `LIMIT 1`; tình huống này chỉ xảy ra khi RB15 đã bị phá, ví dụ qua "
        "lỗi đồng thời ở mục 3.2. Mọi lỗi dùng SQLSTATE `45000`; hàm không trả 0 hay NULL để giả làm một mức giá.")
    R.code("""IF TIME(v_GioBatDau) < '12:00:00' THEN SET v_KhungGio = 'SANG';
ELSEIF TIME(v_GioBatDau) < '18:00:00' THEN SET v_KhungGio = 'CHIEU';
ELSE SET v_KhungGio = 'TOI';
END IF;

-- cur_Gia: MucGia khớp 4 điều kiện và HieuLucTu <= GioBatDau < HieuLucDen
OPEN cur_Gia;
doc_Gia: LOOP
    FETCH cur_Gia INTO v_MucGia;
    IF v_HetDuLieu THEN LEAVE doc_Gia; END IF;
    SET v_SoQuyTac = v_SoQuyTac + 1;
    IF v_SoQuyTac > 1 THEN
        CLOSE cur_Gia;
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT =
            'Co nhieu quy tac gia phu hop; du lieu vi pham RB15';
    END IF;
    SET v_GiaApDung = v_MucGia;
END LOOP doc_Gia;
CLOSE cur_Gia;""")
    R.p("Hàm được khai báo `NOT DETERMINISTIC READS SQL DATA` vì cùng đầu vào có thể cho kết quả khác khi bảng "
        "giá thay đổi, và `SQL SECURITY INVOKER` nên người gọi cần quyền đọc các bảng liên quan. Backend gọi hàm "
        "cho mọi cặp loại ghế – loại vé (5 × 5 lần với dữ liệu mẫu) khi người dùng mở chi tiết một suất chiếu; ô nào hàm báo lỗi "
        "hiển thị ký hiệu “—”, kèm thông báo lỗi của hàm trong tooltip.")
    lbl = R.label("Bảng", "3")
    R.table(lbl, "Kết quả thực thi fn_GiaVeApDung đã ghi nhận (tests/results/price_rule_mysql8.json)",
            ["Ca", "Nội dung", "Kết quả thực tế"],
            [
                ["F01", "Người lớn, 2D, tối, ghế thường (`fn_GiaVeApDung(8, 1, 1)`)", "95000"],
                ["F02, F03", "Học sinh – sinh viên ghế thường; người lớn ghế VIP (suất 8)", "75000; 110000"],
                ["F04–F06", "2D sáng người lớn, sáng trẻ em, chiều người lớn", "70000; 55000; 80000"],
                ["F07–F10", "3D; IMAX ghế thường; IMAX ghế VIP; 4DX suất đã chiếu", "120000; 180000; 200000; 190000"],
                ["F11", "Tổ hợp hợp lệ nhưng không có quy tắc giá", "Lỗi 1644 “Khong co quy tac gia phu hop”"],
                ["F12–F20", "Tham số NULL, bằng 0 hoặc âm", "Lỗi 1644 “…phai la so nguyen duong”"],
                ["F21–F23", "Suất, loại ghế, loại vé không tồn tại", "Lỗi 1644 với thông báo tương ứng"],
                ["F27, F29", "Giờ chiếu đúng mốc chuyển giá; đúng `HieuLucDen`", "Lấy giá mới; lỗi thiếu giá"],
                ["F31–F34", "Biên khung giờ 11:59:59, 12:00, 17:59:59, 18:00", "70000; 80000; 80000; 95000"],
                ["F36", "Suất thuộc hiệu lực của quy tắc cũ", "90000 (giá lịch sử)"],
                ["F37, F47", "Hai quy tắc cùng khớp, kể cả cùng giá (trên bảng tạm)", "Lỗi 1644 “Co nhieu quy tac…”"],
            ], [2.2, 8.6, 5.2], size=10)

    R.h3("Hàm fn_AvailablePoints")
    R.p("Hàm trả về số điểm khả dụng (`INT`) của một khách hàng, là đại lượng mà RB11 dùng làm giới hạn trên của "
        "số điểm được dùng cho một đơn. Điểm khả dụng bằng điểm tích lũy hợp lệ trừ điểm đang bị giữ. Điểm tích "
        "lũy được tính bằng con trỏ duyệt `POINT_HISTORY` của khách, kết nối trái với `BOOKING` để lấy trạng "
        "thái đơn ngay trong con trỏ. Bản ghi `DIEU_CHINH` luôn được tính; bản ghi `TICH` hoặc `TIEU` chỉ được tính "
        "khi không gắn đơn hoặc đơn đã thanh toán, nên điểm tích của đơn hủy, hết hạn không được nhận và điểm đã "
        "tiêu cho các đơn đó được xem như hoàn lại. Điểm đang giữ là tổng `SoDiemSuDung` của các đơn "
        "`CHO_THANH_TOAN` còn hạn giữ chỗ (`HanGiuCho > NOW()`).")
    R.p("Hàm kiểm tra tham số theo ba mức: mã NULL, tài khoản không tồn tại và tài khoản không phải khách hàng "
        "đều phát lỗi với thông báo có mã tài khoản. Tài khoản bị khóa trả về 0. Nếu kết quả âm, tức dữ liệu đã "
        "vi phạm RB11, hàm trả về 0. Lấy trạng thái đơn trong cùng con trỏ là quyết định có chủ ý: một lệnh "
        "`SELECT ... INTO` không có dòng bên trong vòng lặp sẽ kích hoạt handler `NOT FOUND` và làm vòng lặp "
        "dừng sớm.")
    R.code("""DECLARE cur_LichSu CURSOR FOR
    SELECT ph.LoaiBienDong, ph.SoDiemThayDoi, b.TrangThai
      FROM POINT_HISTORY ph
      LEFT JOIN BOOKING b ON b.MaDon = ph.MaDon
     WHERE ph.MaTKKhachHang = p_MaTK
     ORDER BY ph.SoThuTu;
...
duyet_lich_su: LOOP
    FETCH cur_LichSu INTO v_Loai, v_SoDiem, v_TrangThaiDon;
    IF v_Het THEN LEAVE duyet_lich_su; END IF;
    IF v_Loai = 'DIEU_CHINH' OR v_TrangThaiDon IS NULL
       OR v_TrangThaiDon = 'DA_THANH_TOAN' THEN
        SET v_TichLuy = v_TichLuy + v_SoDiem;
    END IF;
END LOOP;""")
    R.p("Hàm có ba hạn chế. Điểm đang giữ phụ thuộc `NOW()`, nên kết quả thay đổi theo thời điểm gọi. Việc trả 0 "
        "khi kết quả âm che đi dữ liệu sai thay vì báo lỗi. Hàm chưa được ứng dụng hay ràng buộc nào gọi, nên "
        "RB11 vẫn chưa được kiểm tra khi ghi `BOOKING.SoDiemSuDung`.")
    lbl = R.label("Bảng", "3")
    R.table(lbl, "Câu lệnh minh họa fn_AvailablePoints và kết quả thực thi",
            ["Câu lệnh", "Kết quả thực tế", "Giải thích"],
            [
                ["`SELECT fn_AvailablePoints(11)`", "36", "34 − 10 + 12, hai đơn 1 và 8 đã thanh toán"],
                ["`SELECT fn_AvailablePoints(13)`", "40", "Điều chỉnh +50, tiêu −20 và tích +10 ở đơn 4"],
                ["`SELECT fn_AvailablePoints(19)`", "100", "Một bản ghi điều chỉnh không gắn đơn"],
                ["`SELECT fn_AvailablePoints(15)`", "0", "Chưa có lịch sử; đơn 6 đang chờ nhưng không dùng điểm"],
                ["`SELECT fn_AvailablePoints(20)`", "0", "Tài khoản bị khóa"],
                ["`SELECT fn_AvailablePoints(1)`", "Lỗi 1644", "“Tài khoản 1 không phải khách hàng, không có điểm thưởng”"],
                ["`SELECT fn_AvailablePoints(999)`", "Lỗi 1644", "“Tài khoản 999 không tồn tại”"],
                ["`SELECT fn_AvailablePoints(NULL)`", "Lỗi 1644", "“Mã tài khoản không được để trống”"],
            ], [5.0, 2.4, 8.6], size=10)
    lbl = R.label("Bảng", "3")
    R.p(f"{lbl} kiểm tra hai hàm theo các tiêu chí của yêu cầu 2.4.")
    R.table(lbl, "Đối chiếu yêu cầu 2.4",
            ["Tiêu chí", "fn_GiaVeApDung", "fn_AvailablePoints"],
            [
                ["IF và/hoặc LOOP để tính toán", "IF/ELSEIF suy khung giờ; LOOP đếm quy tắc khớp", "LOOP cộng điểm; IF lọc bản ghi, chặn số âm"],
                ["Sử dụng con trỏ", "`cur_Gia` trên `PRICE_RULE`", "`cur_LichSu` trên `POINT_HISTORY` ⟕ `BOOKING`"],
                ["Truy vấn dữ liệu để tính toán", "`SHOWTIME`, `SEAT_TYPE`, `TICKET_TYPE`, `PRICE_RULE`",
                 "`USER_ACCOUNT`, `CUSTOMER`, `POINT_HISTORY`, `BOOKING`"],
                ["Tham số đầu vào và kiểm tra", "3 tham số; NULL, không dương, không tồn tại", "1 tham số; NULL, không tồn tại, không phải khách hàng"],
                ["Câu lệnh minh họa", "Có kết quả thực thi (Bảng 3.10)", "Có kết quả thực thi (Bảng 3.11)"],
            ], [4.2, 5.9, 5.9], size=10)


def chapter4(R):
    R.h1("4. Hiện thực ứng dụng")
    R.h2("4.1. Kiến trúc và kết nối cơ sở dữ liệu")
    lblf = R.label("Hình", "4")
    R.p(f"Ứng dụng Cinema Admin gồm ba tầng (Hình 4.1). Frontend viết bằng React 18 và Ant Design, chạy bằng "
        "Vite ở cổng 5173. Backend dùng Node.js, Express và thư viện `mysql2` ở cổng 4000. Cơ sở dữ liệu là "
        "`cgv_db` trên MySQL 8.0. Trình duyệt gửi yêu cầu `/api/...` đến Vite, Vite chuyển tiếp sang backend. "
        "Trong backend, lớp route kiểm tra tham số HTTP (mã là số nguyên dương, ngày có dạng `YYYY-MM-DD`), "
        "lớp repository gọi thủ tục bằng `CALL` hoặc đọc danh mục bằng `SELECT` qua một connection pool. "
        "Pool dùng `charset utf8mb4` để giữ đúng tiếng Việt và `dateStrings: true` để ngày giờ được trả về "
        "dưới dạng chuỗi, không bị đổi múi giờ.")
    R.figure(lblf, "Kiến trúc ứng dụng Cinema Admin", FIG / "architecture.png", 8.5)
    R.p("Lỗi được xử lý tập trung trong `SqlErrorMapper`: mã 1644 (từ `SIGNAL`) và 1048, 3819 (NOT NULL, "
        "CHECK) thành HTTP 400; 1062 (trùng khóa) và 1451, 1452 (khóa ngoại) thành HTTP 409; lỗi kết nối thành "
        "HTTP 503. Thông báo gốc của thủ tục được giữ nguyên trong trường `message`. Frontend có hai chế độ. "
        "Lệnh `npm run dev` nạp `frontend/.env.live` (`VITE_USE_MOCK=false`) và gọi backend thật. Lệnh "
        "`npm run dev:mock` dùng `MockAdapter` với dữ liệu giả trong `frontend/src/mock` và không truy cập cơ sở "
        "dữ liệu; chế độ này không được dùng làm bằng chứng kết nối trong báo cáo.")
    lbl = R.label("Bảng", "4")
    R.table(lbl, "API của backend và đối tượng SQL tương ứng (đối chiếu với mã nguồn backend/src)",
            ["Phương thức và đường dẫn", "Chức năng", "Đối tượng SQL"],
            [
                ["GET `/api/health`", "Kiểm tra kết nối", "`SELECT DATABASE(), VERSION()`"],
                ["GET `/api/genres`, `/api/cinemas`", "Danh mục cho bộ lọc", "`SELECT` trên `GENRE`, `CINEMA`"],
                ["GET `/api/movies/options`", "Danh sách phim cho ô chọn", "`SELECT` trên `MOVIE`"],
                ["GET `/api/movies`", "Tìm kiếm phim", "`CALL sp_SearchMovies`"],
                ["GET `/api/movies/:id`", "Nạp phim vào form sửa", "`SELECT` trên `MOVIE`, `MOVIE_GENRE`, `MOVIE_ACTOR`"],
                ["POST `/api/movies`", "Thêm phim", "`CALL sp_ThemPhim(..., @ma)`, `SELECT @ma`"],
                ["PUT `/api/movies/:id`", "Sửa phim", "`CALL sp_SuaPhim`"],
                ["DELETE `/api/movies/:id`", "Xóa phim", "`CALL sp_XoaPhim`"],
                ["GET `/api/showtimes`", "Suất mở bán theo rạp, ngày", "`SELECT` trên `SHOWTIME`, `CINEMA`, `SCREENING_ROOM`"],
                ["GET `/api/showtimes/:id/detail`", "Chi tiết suất, số ghế, bảng giá", "`SELECT` đếm ghế; `fn_GiaVeApDung`"],
                ["GET `/api/statistics/occupancy`", "Thống kê lấp đầy", "`CALL sp_ThongKeLapDayGhe`"],
            ], [5.3, 4.5, 6.2], size=10)

    R.h2("4.2. Các chức năng của ứng dụng")
    R.p("Ứng dụng có ba màn hình, tương ứng với yêu cầu 3.1–3.3 như ở Bảng 4.2. Các ảnh dưới đây được chụp ngày "
        "06/12/2026 khi frontend chạy ở chế độ kết nối (`VITE_USE_MOCK=false`), backend kết nối máy chủ MySQL "
        "kiểm thử đã nạp `cgv_db` và dữ liệu mẫu. Giao diện dùng nền tối theo thiết kế của ứng dụng.")
    lbl = R.label("Bảng", "4")
    R.table(lbl, "Ánh xạ yêu cầu phần 3 với màn hình",
            ["Yêu cầu", "Màn hình (đường dẫn)", "Đối tượng SQL được gọi"],
            [
                ["3.1 Thêm, sửa, xóa trên bảng của 2.1", "Quản lý phim (`/movies`), hộp thoại thêm/sửa",
                 "`sp_ThemPhim`, `sp_SuaPhim`, `sp_XoaPhim`"],
                ["3.2 Danh sách từ thủ tục 2.3, tìm kiếm, sắp xếp, sửa/xóa", "Quản lý phim (`/movies`)", "`sp_SearchMovies`"],
                ["3.3 Giao diện cho thủ tục 2.3 khác hoặc hàm 2.4", "Thống kê (`/statistics`); Tra cứu suất chiếu (`/showtimes`)",
                 "`sp_ThongKeLapDayGhe`; `fn_GiaVeApDung`"],
            ], [5.0, 5.6, 5.4], size=10)
    R.h3("Màn hình Quản lý phim")
    f1, f2 = R.label("Hình", "4"), R.label("Hình", "4")
    R.p("Màn hình hiển thị danh sách phim lấy từ `sp_SearchMovies`. Thanh lọc có bốn điều khiển tương ứng với "
        "bốn tham số của thủ tục: ô nhập tên phim, ô chọn thể loại, ô chọn rạp có suất chiếu và bộ chọn ngày. "
        "Bảng hỗ trợ sắp xếp phía client theo tên, thời lượng và ngày khởi chiếu. Nút “Thêm phim mới” và nút sửa "
        "trên từng dòng mở cùng một hộp thoại; khi sửa, dữ liệu được nạp từ `GET /api/movies/:id`. Nút xóa yêu "
        f"cầu xác nhận trước khi gọi `sp_XoaPhim`; nếu thủ tục từ chối, thông báo lỗi của thủ tục được hiển thị. "
        f"{f1} là kết quả lọc theo thể loại Khoa học viễn tưởng: năm phim, khớp với kết quả gọi thủ tục trực "
        "tiếp ở Bảng 3.7.")
    R.figure(f1, "Màn hình Quản lý phim, lọc theo thể loại (dữ liệu từ sp_SearchMovies)",
             FIG / "ui_movies_filter.png", 15.5)
    R.p("Form kiểm tra dữ liệu trước khi gửi: tên phim bắt buộc và tối đa 200 ký tự, thời lượng lớn hơn 0, ngày "
        "khởi chiếu bắt buộc, ngôn ngữ bắt buộc và tối đa 50 ký tự, ít nhất một thể loại, tên diễn viên tối đa "
        "100 ký tự, đường dẫn trailer và poster tối đa 255 ký tự và đúng dạng URL. Các lỗi mà chỉ cơ sở dữ liệu "
        "phát hiện được, như trùng tên và ngày khởi chiếu hay đổi thời lượng khi còn suất mở bán, được ánh xạ "
        "về đúng ô nhập theo từ khóa trong thông báo (`MovieErrorFieldMap.js`); thông báo không khớp từ khóa nào "
        f"được hiển thị dạng notification. Trong {f2}, form hợp lệ nên được gửi đi; `sp_ThemPhim` từ chối vì "
        "trùng tên và ngày khởi chiếu với phim 1, và thông báo của thủ tục hiện dưới ô Tên phim.")
    R.figure(f2, "Lỗi từ sp_ThemPhim (thêm lại phim Inception, 24/10/2026) hiển thị tại ô Tên phim",
             FIG / "ui_movies_duplicate_error_modal.png", 10.5)
    R.h3("Màn hình Tra cứu suất chiếu")
    f3 = R.label("Hình", "4")
    R.p("Người dùng chọn rạp (bắt buộc), ngày trên dải ngày, có thể thêm từ khóa và thể loại. Màn hình gọi đồng "
        "thời `sp_SearchMovies` với rạp và ngày đã chọn, và `GET /api/showtimes` để lấy các suất mở bán, sau đó "
        "ghép theo mã phim. Khi chọn một giờ chiếu, bảng chi tiết hiển thị số ghế trống, đang giữ, đã bán và bảng "
        "giá theo loại ghế và loại vé (5 × 5 với dữ liệu mẫu), mỗi ô là kết quả của `fn_GiaVeApDung`; ô mà hàm "
        f"báo lỗi hiển thị “—”. {f3} chọn suất 6 (Dune: Part Two, IMAX, 19:00 ngày 07/11/2026): 22 ghế trống, 2 "
        "ghế đang giữ của đơn 6; chỉ hai tổ hợp IMAX người lớn có quy tắc giá (180.000 và 200.000 đồng, quy tắc "
        "10 và 11), các ô khác không có quy tắc nên hiển thị “—”.")
    R.figure(f3, "Tra cứu suất chiếu và bảng giá từ fn_GiaVeApDung cho suất 6", FIG / "ui_showtime_detail.png", 15.5)
    R.h3("Màn hình Thống kê lấp đầy ghế")
    f4, f5 = R.label("Hình", "4"), R.label("Hình", "4")
    R.p("Bộ lọc gồm tháng/năm, phim và tỷ lệ tối thiểu (0–100, kiểm tra trên form và trong thủ tục). Kết quả "
        "của `sp_ThongKeLapDayGhe` được hiển thị dưới dạng thẻ chỉ số và bảng có thể sắp xếp theo tỷ lệ. Mốc xét "
        "ghế đang giữ là hằng `VITE_DEMO_NOW` (mặc định `2026-11-06T10:25:00`) để kết quả khớp với dữ liệu mẫu. "
        f"{f4} là thống kê tháng 11/2026, trùng với Bảng 3.8; {f5} thêm ngưỡng 10% (tham số của `HAVING`) nên chỉ "
        "còn suất 2, 1 và 7.")
    R.figure(f4, "Thống kê tỷ lệ lấp đầy ghế tháng 11/2026", FIG / "ui_statistics.png", 15.5)
    R.figure(f5, "Thống kê tháng 11/2026 với tỷ lệ tối thiểu 10%", FIG / "ui_statistics_having.png", 15.5)
    R.p("`fn_AvailablePoints` không có giao diện. Yêu cầu 3.3 chỉ cần một thủ tục hoặc hàm khác, nên điều này "
        "không làm thiếu yêu cầu, nhưng hàm chỉ được minh họa bằng câu lệnh SQL (Bảng 3.11).")


def chapter5(R):
    R.h1("5. Kiểm thử và đánh giá")
    R.h2("5.1. Kiểm thử cơ sở dữ liệu và ứng dụng")
    R.p("Repository có hai bộ kiểm thử SQL. Bộ thứ nhất là `tests/price_rule.sql` (105 ca: 54 ca trigger RB15, "
        "49 ca `fn_GiaVeApDung`, 2 ca kiểm tra hoàn tác) và trình chạy `tests/run_price_rule.py`. Trình chạy tạo "
        "một cơ sở dữ liệu tạm có tên ngẫu nhiên, nạp lược đồ, dữ liệu mẫu và hai tệp giá vé, chạy bộ SQL, so "
        "sánh toàn bộ nội dung năm bảng liên quan trước và sau khi chạy, chạy sáu lịch giao dịch đồng thời rồi "
        "xóa cơ sở dữ liệu tạm. Lần chạy ngày 06/12/2026 cho 114 ca, 113 PASS, 1 FAIL. Ca FAIL là lịch UPDATE đồng thời ở mức `READ COMMITTED` đã phân tích ở mục 3.2.")
    lbl_g = R.label("Bảng", "5")
    R.p("Bộ thứ hai là `tests/test_cgv.sql`. Mỗi ca so sánh mã lỗi, SQLSTATE và thông báo với kỳ vọng; các nhóm "
        "ghi dữ liệu chạy trong giao dịch rồi hoàn tác hoặc tự dọn dữ liệu thử. Tệp được chạy trên cơ sở dữ liệu "
        f"vừa nạp `sql/01`–`06` như hướng dẫn ở đầu tệp; kết quả theo nhóm ở {lbl_g}. Chạy trên cơ sở dữ liệu "
        "đã nạp đủ `sql/01`–`09` cho cùng kết quả: cả 460 ca đều PASS.")
    R.table(lbl_g, "Kết quả tests/test_cgv.sql theo nhóm (MySQL 8.0.46, 06/12/2026)",
            ["Nhóm", "Nội dung", "Số ca", "PASS", "FAIL"],
            [
                ["SCHEMA", "Bảng, PK, FK, CHECK, chỉ mục, trigger, routine", "42", "42", "0"],
                ["DATA", "Ràng buộc nghiệp vụ trên dữ liệu mẫu", "13", "13", "0"],
                ["CONSTRAINT", "Mã lỗi của PK, UNIQUE, NOT NULL, FK, CHECK, CASCADE", "212", "212", "0"],
                ["TRIGGER RB15", "Chống chồng lấn quy tắc giá", "27", "27", "0"],
                ["TRIGGER SucChua", "Duy trì sức chứa phòng", "31", "31", "0"],
                ["PROCEDURE", "`sp_ThemPhim`, `sp_SuaPhim`, `sp_XoaPhim`", "82", "82", "0"],
                ["FUNCTION", "`fn_GiaVeApDung`", "53", "53", "0"],
                ["Tổng", "", "460", "460", "0"],
            ], [3.4, 8.6, 1.4, 1.4, 1.2], size=10, center_cols=(2, 3, 4))
    R.p("Repository chưa có kiểm thử tự động cho `sp_SearchMovies`, `sp_ThongKeLapDayGhe`, `fn_AvailablePoints`, "
        "backend và frontend. Các đối tượng này được kiểm tra bằng câu lệnh minh họa ở chương 3 (kết quả lưu tại "
        "`docs/report/evidence/demo_statements.json`) và bằng thao tác trên giao diện ở chương 4.")
    lbl = R.label("Bảng", "5")
    R.p(f"{lbl} tổng hợp các ca kiểm thử tiêu biểu từ ba nguồn trên. Mã ca gốc ghi trong ngoặc.")
    R.table(lbl, "Các ca kiểm thử tiêu biểu",
            ["Mã", "Nội dung", "Đầu vào", "Kết quả mong đợi", "Thực tế", "Trạng thái"],
            [
                ["TC01", "RB15: trùng hoàn toàn (T02)", "INSERT cùng tổ hợp, cùng khoảng", "Lỗi 1644 RB15", "Lỗi 1644 RB15", "PASS"],
                ["TC02", "RB15: tiếp giáp (T07)", "Khoảng mới kết thúc tại đầu khoảng cũ", "Thành công", "Thành công", "PASS"],
                ["TC03", "RB15: UPDATE chỉ giá (T18)", "Đổi `MucGia`", "Thành công", "Thành công", "PASS"],
                ["TC04", "Khoảng rỗng (T22)", "`HieuLucTu = HieuLucDen`", "Lỗi 3819 CHECK", "Lỗi 3819 CHECK", "PASS"],
                ["TC05", "RB15: hai dòng mới tự giao (T41)", "INSERT 2 dòng giao nhau", "Lỗi 1644, không lưu", "Lỗi 1644", "PASS"],
                ["TC06", "RB15 đồng thời, READ COMMITTED", "2 phiên UPDATE thành cùng khoảng", "Một phiên bị từ chối",
                 "Cả hai commit, 1 cặp chồng lấn", "FAIL"],
                ["TC07", "Khoảng ngược (C94, R22)", "INSERT `HieuLucTu > HieuLucDen`", "Lỗi 3819 CHECK",
                 "Lỗi 3819 CHECK", "PASS"],
                ["TC08", "Giá 2D tối người lớn (F01)", "`fn_GiaVeApDung(8,1,1)`", "95000", "95000", "PASS"],
                ["TC09", "Biên khung giờ (F32)", "Suất lúc 12:00:00", "Giá chiều 80000", "80000", "PASS"],
                ["TC10", "Biên hiệu lực (F29)", "Giờ chiếu bằng `HieuLucDen`", "Lỗi thiếu giá", "Lỗi 1644", "PASS"],
                ["TC11", "Dữ liệu mơ hồ (F37)", "2 quy tắc cùng khớp", "Lỗi 1644", "Lỗi 1644", "PASS"],
                ["TC12", "Thêm phim hợp lệ (P01)", "2 thể loại, 2 diễn viên", "Thành công", "Thành công", "PASS"],
                ["TC13", "Thêm phim, thể loại sai (P25)", "`'[999]'`", "Lỗi 1644", "Lỗi 1644", "PASS"],
                ["TC14", "Tên diễn viên 100/101 ký tự (P30, P27)", "Tên dài 100 và 101 ký tự", "Chấp nhận; lỗi 1644",
                 "Chấp nhận; lỗi 1644", "PASS"],
                ["TC15", "Sửa thời lượng khi còn suất mở bán (P58)", "Phim có suất `MO_BAN`", "Lỗi 1644", "Lỗi 1644", "PASS"],
                ["TC16", "Xóa phim chỉ có suất đã hủy (P67)", "Phim chỉ có suất `HUY`", "Lỗi 1644", "Lỗi 1644", "PASS"],
                ["TC17", "Xóa phim có đánh giá (P72)", "Phim có 1 review", "Lỗi 1644", "Lỗi 1644", "PASS"],
                ["TC18", "SucChua bỏ qua giá trị nhập (T03)", "INSERT phòng với `SucChua = 500`", "`SucChua = 0`", "0", "PASS"],
                ["TC19", "SucChua khi chuyển ghế (T13)", "UPDATE `SoPhong` của 1 ghế", "Phòng cũ 3, phòng mới 4", "3 và 4", "PASS"],
                ["TC20", "Tìm kiếm không dấu", "`sp_SearchMovies('mat biec',…)`", "1 dòng Mắt Biếc", "1 dòng Mắt Biếc", "PASS"],
                ["TC21", "Thống kê: tháng sai", "`sp_ThongKeLapDayGhe(13, 2026, …)`", "Lỗi 1644", "Lỗi 1644", "PASS"],
                ["TC22", "Thống kê: HAVING", "Ngưỡng 5, mốc NULL (06/12/2026)", "Suất 2, 1, 7, 3, 4, 8", "Suất 2, 1, 7, 3, 4, 8", "PASS"],
                ["TC23", "Điểm khả dụng (khách 13)", "`fn_AvailablePoints(13)`", "40", "40", "PASS"],
                ["TC24", "Điểm: không phải khách hàng", "`fn_AvailablePoints(1)`", "Lỗi 1644", "Lỗi 1644", "PASS"],
                ["TC25", "Ứng dụng: lỗi trùng phim", "Thêm Inception, 24/10/2026 trên form", "Lỗi dưới ô Tên phim",
                 "Như Hình 4.3", "PASS"],
                ["TC26", "Ứng dụng: kết nối", "GET `/api/health`", "`status: UP`, `db: cgv_db`",
                 "`UP`, `cgv_db`, 8.0.46", "PASS"],
            ], [1.1, 3.4, 3.3, 3.0, 2.7, 2.5], size=9, center_cols=(0, 5))

    R.h2("5.2. Đánh giá kết quả và hạn chế")
    lbl = R.label("Bảng", "5")
    R.p(f"{lbl} đối chiếu mức độ đáp ứng từng yêu cầu của spec dựa trên mã nguồn và kết quả thực thi.")
    R.table(lbl, "Mức độ đáp ứng yêu cầu của spec",
            ["Yêu cầu", "Mức độ", "Căn cứ và ghi chú"],
            [
                ["1.1 Tạo bảng, ràng buộc", "Đáp ứng một phần", "Đủ 27 bảng, PK, FK, CHECK; 6 RB chưa hiện thực (Bảng 2.4)"],
                ["1.2 Dữ liệu mẫu ≥ 5 dòng mỗi bảng", "Đáp ứng", "27/27 bảng có ít nhất 5 dòng, thỏa 13 ca DATA (Bảng 2.5, 5.1)"],
                ["2.1 Thủ tục thêm, sửa, xóa", "Đáp ứng", "Kiểm tra dữ liệu, thông báo cụ thể, điều kiện xóa có lý do; 82/82 ca đạt"],
                ["2.2.1 Trigger ràng buộc nghiệp vụ", "Đáp ứng", "RB15; 27/27 ca đạt; giới hạn đồng thời ở READ COMMITTED"],
                ["2.2.2 Trigger thuộc tính dẫn xuất", "Đáp ứng", "`SucChua` qua 4 trigger; 31/31 ca đạt"],
                ["2.3 Hai thủ tục truy vấn", "Đáp ứng", "Đủ tiêu chí (Bảng 3.9); thủ tục 2 có thêm lệnh kiểm tra tham số"],
                ["2.4 Hai hàm", "Đáp ứng", "Đủ tiêu chí (Bảng 3.12)"],
                ["3.1 Giao diện thêm, sửa, xóa", "Đáp ứng", "Gọi thủ tục 2.1 qua API; Hình 4.3"],
                ["3.2 Giao diện danh sách", "Đáp ứng", "Gọi `sp_SearchMovies`; tìm kiếm, sắp xếp, sửa, xóa từ danh sách; Hình 4.2"],
                ["3.3 Giao diện thủ tục hoặc hàm khác", "Đáp ứng", "`fn_GiaVeApDung`, `sp_ThongKeLapDayGhe`; Hình 4.4–4.6"],
                ["Mỗi thành viên viết ít nhất một câu phần 2", "Cần nhóm xác nhận", "Theo lịch sử git, mỗi thành viên có liên quan đến ít nhất một đối tượng"],
                ["Không có đối tượng nội dung gần giống nhau", "Đáp ứng", "Bảy nhóm đối tượng xử lý bảy bài toán khác nhau"],
            ], [4.6, 3.2, 8.2], size=10)
    R.p("Hạn chế lớn nhất nằm ở phạm vi ràng buộc. Sáu ràng buộc ngữ nghĩa RB1, RB2, RB3, RB6, RB7, RB10 và ràng "
        "buộc đặc biệt hóa của `USER_ACCOUNT` chưa được hiện thực; dữ liệu mẫu thỏa các ràng buộc này vì được soạn "
        "thủ công và được kiểm tra bằng truy vấn trong bộ kiểm thử, không phải vì cơ sở dữ liệu ngăn vi phạm. "
        "Không có thủ tục cho luồng giữ ghế, đặt vé và thanh toán, nên RB5, RB8 và RB11 chỉ được bảo đảm ở phần "
        "biểu diễn được bằng khóa và `CHECK`.")
    R.p("Về dữ liệu mẫu, một số giá trị phụ thuộc mốc thời gian: dữ liệu lấy ngày 06/11/2026 làm hiện tại, còn `fn_AvailablePoints` và `sp_ThongKeLapDayGhe` (khi "
        "không truyền mốc) dùng `NOW()`. Khi chạy sau ngày này, ghế và điểm đang giữ của đơn 6 được xem là đã "
        "hết hạn (TC22); cần truyền mốc xét tường minh để tái hiện kết quả ở Bảng 3.8.")
    R.p("Về các đối tượng ở phần 2, trigger RB15 không bảo đảm ràng buộc khi hai phiên ở mức `READ COMMITTED` "
        "cùng sửa giá. `SucChua` có thể bị ghi đè bằng `UPDATE` trực tiếp trên `SCREENING_ROOM`; "
        "ngoài ra, khi trigger đã tồn tại, câu `INSERT INTO SEAT ... SELECT ... FROM SCREENING_ROOM` (cách tệp "
        "02 sinh ghế) bị MySQL từ chối với lỗi 1442 vì trigger cập nhật đúng bảng mà câu lệnh đang đọc. "
        "Hai quy ước của `fn_GiaVeApDung` (mốc khung giờ, xét hiệu lực theo giờ chiếu) do nhóm tự đặt, chưa có "
        "trong BTL1. Kiểm tra trùng phim trong `sp_ThemPhim` không có ràng buộc `UNIQUE` hỗ trợ. "
        "`fn_AvailablePoints` không được gọi ở đâu, nên RB11 vẫn chưa được kiểm tra khi ghi dữ liệu.")
    R.p("Về ứng dụng, Cinema Admin không có đăng nhập và phân quyền; mọi người truy cập được đều có quyền của "
        "quản trị viên. Ứng dụng chưa có kiểm thử tự động; các chức năng được kiểm tra thủ công qua giao diện ở "
        "chương 4.")


def conclusion(R):
    R.h1("Kết luận")
    R.p("Bài tập lớn 2 đã hiện thực đủ 27 bảng của lược đồ BTL1 trên MySQL 8.0 với 40 khóa ngoại và 43 ràng "
        "buộc `CHECK`, trong đó khóa ngoại ghép được dùng để hiện thực một phần RB4 và RB13. Phần 2 gồm ba thủ "
        "tục quản lý phim có kiểm tra dữ liệu và điều kiện xóa, hai nhóm trigger cho RB15 và thuộc tính dẫn xuất "
        "`SucChua`, hai thủ tục truy vấn và hai hàm dùng con trỏ. Ứng dụng Cinema Admin gọi các thủ tục và hàm "
        "này qua backend Express. Trên MySQL 8.0.46, `tests/test_cgv.sql` đạt 460/460 ca và bộ kiểm thử giá vé "
        "đạt 113/114 ca; các câu lệnh minh họa của cả chín đối tượng cho kết quả đúng như phân tích.")
    R.p("Việc cần hoàn thành trước khi nộp là xác nhận bảng phân công. Về thiết kế, các ràng buộc "
        "RB1, RB3, RB6, RB7, RB10 và vấn đề đồng thời của RB15 là phần còn để ngỏ.")


def references(R):
    R.h1("Tài liệu tham khảo")
    refs = [
        "Khoa Khoa học và Kỹ thuật Máy tính, Trường Đại học Bách Khoa – ĐHQG TP.HCM. Bài tập lớn số 2 – Hệ cơ sở dữ liệu "
        "(tệp “Mô tả BTL2-2.pdf”).",
        "Nhóm L04_N1. Phân tích, mô tả và thiết kế hệ cơ sở dữ liệu quản lý hệ thống đặt vé xem phim CGV – Báo cáo Bài tập "
        "lớn 1, tháng 10/2026 (tệp “L04_N1_CGV_2412661_2413364_2413358_2412677_2411553.pdf”).",
        "Oracle. MySQL 8.0 Reference Manual – CREATE TRIGGER Statement. https://dev.mysql.com/doc/refman/8.0/en/create-trigger.html",
        "Oracle. MySQL 8.0 Reference Manual – Cursors. https://dev.mysql.com/doc/refman/8.0/en/cursors.html",
        "Oracle. MySQL 8.0 Reference Manual – CHECK Constraints. https://dev.mysql.com/doc/refman/8.0/en/create-table-check-constraints.html",
        "Oracle. MySQL 8.0 Reference Manual – The JSON_TABLE Function. https://dev.mysql.com/doc/refman/8.0/en/json-table-functions.html",
        "Oracle. MySQL 8.0 Reference Manual – Transaction Isolation Levels. "
        "https://dev.mysql.com/doc/refman/8.0/en/innodb-transaction-isolation-levels.html",
        "Oracle. MySQL 8.0 Reference Manual – Stored Program Binary Logging. "
        "https://dev.mysql.com/doc/refman/8.0/en/stored-programs-logging.html",
    ]
    for i, r in enumerate(refs, 1):
        para = R.doc.add_paragraph(style="Normal")
        para.paragraph_format.left_indent = Cm(1)
        para.paragraph_format.first_line_indent = Cm(-1)
        para.alignment = WD_ALIGN_PARAGRAPH.LEFT
        para.add_run(f"[{i}]\t{r}")


def appendices(R):
    R.h1("Phụ lục A. Hướng dẫn chạy hệ thống")
    R.p("Yêu cầu Node.js 20 trở lên và MySQL 8.0.16 trở lên (cài trên máy hoặc qua Docker). Các lệnh chạy tại "
        "thư mục gốc của repository; thông số kết nối lấy từ `backend/.env` (tạo từ `backend/.env.example`).")
    R.code("""npm run setup      # cài thư viện, tạo backend/.env, tạo lại cgv_db
npm run dev        # backend :4000 và frontend :5173, gọi MySQL thật
npm run db:reload  # nạp lại sql/03..09, giữ dữ liệu
npm run db:reset   # xóa và tạo lại cgv_db (mất dữ liệu đã thêm)
npm run db:check   # kiểm tra kết nối và sự tồn tại của cgv_db
npm run dev:mock   # chỉ frontend với dữ liệu giả, KHÔNG kết nối MySQL""")
    R.p("Có thể nạp thủ công bằng MySQL Workbench theo thứ tự `sql/01_schema.sql` đến "
        "`sql/09_function_available_points.sql`. Lưu ý `01_schema.sql` bắt đầu bằng `DROP DATABASE IF EXISTS "
        "cgv_db`. Kiểm tra kết nối của backend bằng `GET http://localhost:4000/api/health`.")

    R.h1("Phụ lục B. Câu lệnh kiểm thử")
    R.p("Chạy hai bộ kiểm thử SQL. Bộ `test_cgv.sql` cần cơ sở dữ liệu vừa nạp tệp 01–06; bộ giá vé dùng cơ sở "
        "dữ liệu tạm riêng và cần tài khoản có quyền tạo, xóa database.")
    R.code("""mysql -uroot -p --table < tests/test_cgv.sql
pip install -r tests/requirements.txt
MYSQL_HOST=127.0.0.1 MYSQL_PORT=3306 MYSQL_USER=root \\
MYSQL_PASSWORD=*** python tests/run_price_rule.py \\
  --report price_rule_result.json""")
    R.p("Các câu lệnh minh họa dùng khi báo cáo, trên dữ liệu mẫu vừa nạp:")
    R.code("""-- 2.1
CALL sp_ThemPhim('Phim thử nghiệm', 120, '2026-12-01', 'Tiếng Việt',
     'Mô tả ngắn', NULL, NULL, 'T13', 'SAP_CHIEU', 'Đạo diễn A',
     '[1,2]', '["Diễn viên A","Diễn viên B"]', @ma);
SELECT @ma;
CALL sp_SuaPhim(@ma, 'Phim thử nghiệm (sửa)', 125, '2026-12-01',
     'Tiếng Việt', 'Mô tả mới', NULL, NULL, 'T16', NULL, 'Đạo diễn A',
     '[1]', NULL);
CALL sp_XoaPhim(1);      -- bị từ chối: phim đã có suất chiếu
CALL sp_XoaPhim(@ma);    -- thành công

-- 2.2.1 (quy tắc 2: 2D, TOI, ghế 1, vé 1, [2026-01-01, 2027-01-01))
INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen,
                        MucGia, MaLoaiGhe, MaLoaiVe)
VALUES ('2D', 'TOI', '2026-06-01', '2026-07-01', 99000, 1, 1);
-- bị từ chối: giao với quy tắc 2
INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen,
                        MucGia, MaLoaiGhe, MaLoaiVe)
VALUES ('2D', 'TOI', '2027-01-01', '2028-01-01', 99000, 1, 1);
-- thành công: tiếp giáp quy tắc 2

-- 2.2.2
SELECT MaRap, SoPhong, SucChua FROM SCREENING_ROOM;      -- mỗi phòng 24
INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe)
VALUES (3, 1, 'E', 1, 1);
SELECT SucChua FROM SCREENING_ROOM
 WHERE MaRap = 3 AND SoPhong = 1;                        -- 25
DELETE FROM SEAT WHERE MaRap = 3 AND SoPhong = 1 AND KyHieuHang = 'E';
SELECT SucChua FROM SCREENING_ROOM
 WHERE MaRap = 3 AND SoPhong = 1;                        -- 24

-- 2.3
CALL sp_SearchMovies('mat biec', NULL, NULL, NULL);
CALL sp_SearchMovies(NULL, NULL, 1, '2026-11-07');
CALL sp_ThongKeLapDayGhe(11, 2026, NULL, NULL, '2026-11-06 10:25:00');
CALL sp_ThongKeLapDayGhe(11, 2026, NULL, 10, '2026-11-06 10:25:00');
CALL sp_ThongKeLapDayGhe(13, 2026, NULL, NULL, NULL);   -- lỗi tháng

-- 2.4
SELECT fn_GiaVeApDung(8, 1, 1), fn_GiaVeApDung(8, 1, 2),
       fn_GiaVeApDung(8, 2, 1);                         -- 95000, 75000, 110000
SELECT fn_GiaVeApDung(999, 1, 1);                       -- lỗi: suất không tồn tại
SELECT fn_AvailablePoints(11), fn_AvailablePoints(13),
       fn_AvailablePoints(20);
SELECT fn_AvailablePoints(1);                           -- lỗi: không phải khách hàng""")

    R.h1("Phụ lục C. Mã SQL của phần 2")
    R.p("Mã dưới đây được trích nguyên văn từ thư mục `sql/` khi sinh báo cáo; các khối chạy thử đặt trong chú "
        "thích ở cuối tệp đã được lược bỏ.")
    for title, fname, marker in (
            ("C.1. sql/03_procedures_movie.sql", "03_procedures_movie.sql", "CHẠY THỬ"),
            ("C.2. sql/04_triggers_room_capacity.sql", "04_triggers_room_capacity.sql", "10 TESTCASE"),
            ("C.3. sql/05_triggers_price_rule.sql", "05_triggers_price_rule.sql", None),
            ("C.4. sql/06_function_ticket_price.sql", "06_function_ticket_price.sql", None),
            ("C.5. sql/07_procedure_search_movies.sql", "07_procedure_search_movies.sql", None),
            ("C.6. sql/08_procedure_occupancy_stats.sql", "08_procedure_occupancy_stats.sql", "CHẠY THỬ"),
            ("C.7. sql/09_function_available_points.sql", "09_function_available_points.sql", None)):
        R.h3(title)
        R.code(sql_source(fname, marker))


def main():
    import sys
    sys.stdout.reconfigure(encoding="utf-8")
    tables = parse_schema()
    assert len(tables) == 27, len(tables)
    assert sum(len(t["fks"]) for t in tables) == 40
    counts = count_seed_rows(tables)
    R = Report()
    cover(R)
    assignment(R)
    toc(R)
    chapter1(R)
    chapter2(R, tables, counts)
    chapter3(R)
    chapter4(R)
    chapter5(R)
    conclusion(R)
    references(R)
    appendices(R)
    R.save()
    print(f"Đã ghi {OUT}")
    print("Số dòng mẫu:", counts)


if __name__ == "__main__":
    main()
