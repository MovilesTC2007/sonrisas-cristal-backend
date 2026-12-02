"""Reportes de Dirección en PDF y Excel.

Las funciones SQL report_export_* ya devuelven las filas calculadas (estados,
retrasos, porcentajes). Aquí solo se les da formato en español y se arma el
archivo: openpyxl para Excel y fpdf (Python puro, sin Pillow) para PDF.
fpdf se eligió porque en desarrollo el entorno de Python vive en un /tmp de
256 MB y reportlab + Pillow no caben.
"""

import io
from collections import Counter
from collections.abc import Callable
from dataclasses import dataclass
from datetime import date, datetime
from decimal import Decimal
from typing import Literal
from zoneinfo import ZoneInfo

from fpdf import FPDF
from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

ReportType = Literal["attendance", "incidents", "turnover", "movements", "coverage"]
FileFormat = Literal["pdf", "xlsx"]

# Arriba de esto el PDF pasa de ~160 páginas; se sugiere Excel (una semana de todas las estancias sí cabe).
MAX_PDF_ROWS = 8000

BUSINESS_ZONE = ZoneInfo("America/Monterrey")
BRAND = "6C4FD1"
ZEBRA = "F4F1FB"

MONTHS = ["enero", "febrero", "marzo", "abril", "mayo", "junio",
          "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]
STATUS_LABELS = {
    "on_time": "A tiempo",
    "minor_delay": "Retardo menor",
    "major_delay": "Retardo mayor",
    "absent": "Falta",
}
LEVEL_LABELS = {"complete": "Completa", "partial": "Parcial", "critical": "Crítica"}
SMALL_WORDS = {"de", "del", "la", "las", "el", "los", "y", "e", "en", "a", "al", "para", "por", "con"}


# ---------------------------------------------------------------- formato


def display_name(text: str | None) -> str:
    """'ESTANCIA INFANTIL LA CASA AMARILLA' -> 'Estancia Infantil la Casa Amarilla'.

    Solo toca textos escritos todo en mayúsculas; las siglas cortas (CAI, AC, DIF) se respetan.
    """
    if not text or text != text.upper():
        return text or ""
    words = []
    for index, word in enumerate(text.split(" ")):
        lower = word.lower()
        if index > 0 and lower in SMALL_WORDS:
            words.append(lower)
        elif len(word) <= 3 and word.isalpha():
            words.append(word)
        else:
            words.append(lower[:1].upper() + lower[1:])
    return " ".join(words)


def range_label(date_from: date, date_to: date) -> str:
    """'1 al 30 de noviembre de 2026' / '24 de noviembre al 2 de diciembre de 2026'."""
    if date_from == date_to:
        return f"{date_from.day} de {MONTHS[date_from.month - 1]} de {date_from.year}"
    if (date_from.year, date_from.month) == (date_to.year, date_to.month):
        return f"{date_from.day} al {date_to.day} de {MONTHS[date_to.month - 1]} de {date_to.year}"
    start = f"{date_from.day} de {MONTHS[date_from.month - 1]}"
    if date_from.year != date_to.year:
        start += f" de {date_from.year}"
    return f"{start} al {date_to.day} de {MONTHS[date_to.month - 1]} de {date_to.year}"


def _status_label(row: dict) -> str:
    if row.get("raw_status") == "Left Early":
        return "Salida anticipada"
    if row["status"] == "absent" and row.get("raw_status") is None:
        return "Falta (sin registro)"
    return STATUS_LABELS.get(row["status"], row["status"])


def _delay(row: dict) -> str:
    minutes = row.get("minutes_late")
    if row["status"] in ("minor_delay", "major_delay") and minutes:
        return f"{minutes} min"
    return ""


def _percent(value: Decimal | float | int | None) -> str:
    if value is None:
        return ""
    return f"{float(value):.1f}%".replace(".0%", "%")


def _text(value: object) -> str:
    """Texto de una celda para el PDF (en Excel se guardan los valores tal cual)."""
    if value is None:
        return ""
    if isinstance(value, date):
        return value.strftime("%d/%m/%Y")
    if isinstance(value, int):
        return f"{value:,}"
    return str(value)


# ---------------------------------------------------------------- definiciones


@dataclass(frozen=True)
class ReportSpec:
    title: str
    slug: str
    sql: str
    headers: list[str]
    widths: list[float]  # proporción de ancho de cada columna en el PDF
    row: Callable[[dict], list]
    summary: Callable[[list[dict]], list[str]] | None = None


def _attendance_row(r: dict) -> list:
    return [
        r["work_date"], display_name(r["daycare"]), r["person"], r["area"], r["entry_hour"] or "",
        r["check_in"] or "—", r["check_out"] or "—", _status_label(r), _delay(r), r["notes"] or "",
    ]


def _status_summary(rows: list[dict]) -> list[str]:
    counts = Counter(_status_label(r) for r in rows)
    return [f"{label}: {count:,}" for label, count in counts.most_common()]


ATTENDANCE_HEADERS = ["Fecha", "Estancia", "Persona", "Área", "Turno", "Entrada", "Salida", "Estado", "Retraso", "Notas"]
ATTENDANCE_WIDTHS = [1.1, 3.2, 2.6, 1.3, 0.8, 0.9, 0.9, 1.6, 0.9, 2.2]

REPORTS: dict[str, ReportSpec] = {
    "attendance": ReportSpec(
        title="Asistencias",
        slug="asistencias",
        sql="report_export_attendance",
        headers=ATTENDANCE_HEADERS,
        widths=ATTENDANCE_WIDTHS,
        row=_attendance_row,
        summary=_status_summary,
    ),
    "incidents": ReportSpec(
        title="Faltas, retardos e incidencias",
        slug="incidencias",
        sql="report_export_incidents",
        headers=ATTENDANCE_HEADERS,
        widths=ATTENDANCE_WIDTHS,
        row=_attendance_row,
        summary=_status_summary,
    ),
    "turnover": ReportSpec(
        title="Rotación: altas, bajas y ausentismo",
        slug="rotacion",
        sql="report_export_turnover",
        headers=["Estancia", "Personal activo", "Altas", "Bajas", "Rotación", "Ausentismo"],
        widths=[5, 1.4, 1, 1, 1.2, 1.2],
        row=lambda r: [
            display_name(r["daycare"]), r["active_staff"], r["hires"], r["departures"],
            _percent(r["turnover_percent"]), _percent(r["absence_percent"]),
        ],
    ),
    "movements": ReportSpec(
        title="Movimientos de personal",
        slug="movimientos",
        sql="report_export_movements",
        headers=["Fecha", "Movimiento", "Persona", "Estancia", "Registró", "Notas"],
        widths=[1.1, 1.2, 2.6, 3.4, 2.4, 3.3],
        row=lambda r: [
            r["action_date"], r["kind"], r["person"], display_name(r["daycare"]), r["actor"], r["notes"] or "",
        ],
        summary=lambda rows: [f"{kind}: {count:,}" for kind, count in Counter(r["kind"] for r in rows).most_common()],
    ),
    "coverage": ReportSpec(
        title="Cobertura por estancia",
        slug="cobertura",
        sql="report_export_coverage",
        headers=["Fecha", "Estancia", "Presentes", "Requeridos", "Cobertura"],
        widths=[1.2, 6, 1.2, 1.2, 1.3],
        row=lambda r: [
            r["work_date"], display_name(r["daycare"]), r["present"], r["required"], LEVEL_LABELS.get(r["level"], r["level"]),
        ],
        summary=lambda rows: [
            f"{LEVEL_LABELS.get(level, level)}: {count:,} estancia-días"
            for level, count in Counter(r["level"] for r in rows).most_common()
        ],
    ),
}


# ---------------------------------------------------------------- armado


@dataclass(frozen=True)
class ReportFile:
    content: bytes
    media_type: str
    filename: str


class TooManyRowsError(Exception):
    def __init__(self, rows: int):
        super().__init__(rows)
        self.rows = rows


def build_report(
    report_type: ReportType,
    file_format: FileFormat,
    rows: list[dict],
    date_from: date,
    date_to: date,
    daycare_name: str | None,
) -> ReportFile:
    spec = REPORTS[report_type]
    data = [spec.row(r) for r in rows]
    meta = [
        ("Periodo", range_label(date_from, date_to)),
        ("Estancia", display_name(daycare_name) if daycare_name else "Todas las estancias"),
        ("Generado", datetime.now(BUSINESS_ZONE).strftime("%d/%m/%Y %H:%M")),
        ("Registros", f"{len(data):,}"),
    ]
    summary = spec.summary(rows) if spec.summary and rows else []
    filename = f"reporte-{spec.slug}-{date_from.isoformat()}_a_{date_to.isoformat()}"

    if file_format == "xlsx":
        content = _build_xlsx(spec, data, meta, summary)
        return ReportFile(content, "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", f"{filename}.xlsx")

    if len(data) > MAX_PDF_ROWS:
        raise TooManyRowsError(len(data))
    return ReportFile(_build_pdf(spec, data, meta, summary), "application/pdf", f"{filename}.pdf")


def _build_xlsx(spec: ReportSpec, data: list[list], meta: list[tuple[str, str]], summary: list[str]) -> bytes:
    wb = Workbook()
    ws = wb.active
    ws.title = "Reporte"

    ws.append([f"Sonrisas de Cristal · {spec.title}"])
    ws["A1"].font = Font(bold=True, size=14, color=BRAND)
    for label, value in meta:
        ws.append([label, value])
        ws.cell(row=ws.max_row, column=1).font = Font(bold=True)
    if summary:
        ws.append(["Resumen", " · ".join(summary)])
        ws.cell(row=ws.max_row, column=1).font = Font(bold=True)
    ws.append([])

    header_row = ws.max_row + 1
    ws.append(spec.headers)
    for col in range(1, len(spec.headers) + 1):
        cell = ws.cell(row=header_row, column=col)
        cell.font = Font(bold=True, color="FFFFFF")
        cell.fill = PatternFill("solid", fgColor=BRAND)
        cell.alignment = Alignment(vertical="center")

    for values in data:
        ws.append(values)
        row = ws.max_row
        for col, value in enumerate(values, start=1):
            if isinstance(value, date):
                ws.cell(row=row, column=col).number_format = "DD/MM/YYYY"
        if (row - header_row) % 2 == 0:
            for col in range(1, len(values) + 1):
                ws.cell(row=row, column=col).fill = PatternFill("solid", fgColor=ZEBRA)

    ws.freeze_panes = ws.cell(row=header_row + 1, column=1)
    if data:
        ws.auto_filter.ref = f"A{header_row}:{get_column_letter(len(spec.headers))}{ws.max_row}"

    for col, header in enumerate(spec.headers, start=1):
        longest = max([len(header)] + [len(_text(values[col - 1])) for values in data[:500]])
        ws.column_dimensions[get_column_letter(col)].width = min(max(10, longest + 2), 50)

    buffer = io.BytesIO()
    wb.save(buffer)
    return buffer.getvalue()


INK = (36, 31, 51)
BRAND_RGB = (108, 79, 209)
ZEBRA_RGB = (244, 241, 251)
LINE_RGB = (236, 230, 218)
ROW_HEIGHT = 5.5
HEADER_HEIGHT = 7


def _latin(text: str) -> str:
    # Las fuentes base del PDF solo cubren latin-1 (sí incluye acentos, ñ y "·").
    return text.replace("—", "-").replace("–", "-").encode("latin-1", "replace").decode("latin-1")


def _fit(pdf: FPDF, text: str, width: float) -> str:
    """Recorta el texto con '...' para que quepa en la celda (con la fuente actual)."""
    limit = width - 2
    if pdf.get_string_width(text) <= limit:
        return text
    while text and pdf.get_string_width(text + "...") > limit:
        text = text[:-1]
    return text + "..."


class _ReportPdf(FPDF):
    def footer(self) -> None:
        self.set_y(-10)
        self.set_font("helvetica", "", 8)
        self.set_text_color(130, 130, 130)
        self.cell(0, 5, _latin(f"Página {self.page_no()} de {{nb}}"), align="R")


def _pdf_header(pdf: FPDF, headers: list[str], widths: list[float]) -> None:
    pdf.set_font("helvetica", "B", 8)
    pdf.set_fill_color(*BRAND_RGB)
    pdf.set_text_color(255, 255, 255)
    for header, width in zip(headers, widths, strict=True):
        pdf.cell(width, HEADER_HEIGHT, _fit(pdf, _latin(header), width), fill=True)
    pdf.ln()
    pdf.set_text_color(*INK)
    pdf.set_font("helvetica", "", 7.5)


def _build_pdf(spec: ReportSpec, data: list[list], meta: list[tuple[str, str]], summary: list[str]) -> bytes:
    pdf = _ReportPdf(orientation="L", unit="mm", format="Letter")
    pdf.set_title(_latin(f"Sonrisas de Cristal - {spec.title}"))
    pdf.set_margins(12, 12, 12)
    # Los saltos de página los maneja la tabla para repetir el encabezado en cada hoja.
    pdf.set_auto_page_break(False)
    pdf.alias_nb_pages()
    pdf.add_page()

    pdf.set_font("helvetica", "B", 16)
    pdf.set_text_color(*BRAND_RGB)
    pdf.cell(0, 9, _latin(f"Sonrisas de Cristal · {spec.title}"), ln=1)
    pdf.set_text_color(*INK)
    pdf.set_font("helvetica", "", 9)
    for label, value in meta:
        pdf.cell(0, 5, _latin(f"{label}: {value}"), ln=1)
    if summary:
        pdf.multi_cell(0, 5, _latin("Resumen: " + " · ".join(summary)))
    pdf.ln(3)

    if not data:
        pdf.cell(0, 6, _latin("No hay registros en este periodo."), ln=1)
        return pdf.output(dest="S").encode("latin-1")

    usable = pdf.w - pdf.l_margin - pdf.r_margin
    total = sum(spec.widths)
    widths = [usable * w / total for w in spec.widths]
    bottom = pdf.h - 14

    pdf.set_draw_color(*LINE_RGB)
    pdf.set_fill_color(*ZEBRA_RGB)
    _pdf_header(pdf, spec.headers, widths)
    for index, values in enumerate(data):
        if pdf.get_y() + ROW_HEIGHT > bottom:
            pdf.add_page()
            _pdf_header(pdf, spec.headers, widths)
        pdf.set_fill_color(*ZEBRA_RGB)
        fill = index % 2 == 1
        for value, width in zip(values, widths, strict=True):
            pdf.cell(width, ROW_HEIGHT, _fit(pdf, _latin(_text(value)), width), border="B", fill=fill)
        pdf.ln()

    return pdf.output(dest="S").encode("latin-1")
