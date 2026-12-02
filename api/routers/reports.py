from datetime import date
from typing import Annotated, Literal
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Response

from db import many, one
from exports import REPORTS, FileFormat, ReportType, TooManyRowsError, build_report
from security import RequesterDep, authorize, get_current_user

router = APIRouter(prefix="/reports", tags=["reports"], dependencies=[Depends(get_current_user)])

Period = Literal["today", "week", "month"]

# Un trimestre: suficiente para reportes de Dirección sin generar archivos enormes.
MAX_EXPORT_DAYS = 93


@router.get("/overview")
def overview(requester: RequesterDep):
    authorize(requester, "get_reports", requester)
    return one("report_overview")["report_overview"]


# GET /daycares ya existe en daycares.py con otra forma (lista simple con geolocalizacion,
# issue #30); el resumen con cobertura de hoy para el dashboard de Direccion vive aqui para
# no pisar esa ruta.
@router.get("/daycares")
def report_daycares(requester: RequesterDep):
    authorize(requester, "get_reports", requester)
    return one("report_daycares")["report_daycares"]


# ref = cualquier fecha dentro de la semana o mes a consultar (por defecto, hoy).
@router.get("/statistics")
def statistics(requester: RequesterDep, period: Period = "today", ref: date | None = None):
    authorize(requester, "get_reports", requester)
    return one("report_statistics", period, ref)["report_statistics"]


@router.get("/history")
def history(requester: RequesterDep, period: Period = "week"):
    authorize(requester, "get_reports", requester)
    return one("report_history", period)["report_history"]


@router.get("/export")
def export_report(
    requester: RequesterDep,
    report_type: Annotated[ReportType, Query(alias="type")],
    file_format: Annotated[FileFormat, Query(alias="format")],
    date_from: Annotated[date, Query(alias="from")],
    date_to: Annotated[date, Query(alias="to")],
    daycare_id: UUID | None = None,
):
    authorize(requester, "get_reports", requester)

    # Nunca se reporta el futuro: el fin se recorta a hoy (zona del negocio).
    date_to = min(date_to, one("local_today")["local_today"])
    if date_from > date_to:
        raise HTTPException(status_code=400, detail="La fecha de inicio debe ser anterior a la fecha de fin")
    if (date_to - date_from).days + 1 > MAX_EXPORT_DAYS:
        raise HTTPException(status_code=400, detail=f"El periodo máximo es de {MAX_EXPORT_DAYS} días")

    daycare_name = one("get_daycare_by_id", daycare_id, detail="Estancia no encontrada")["name"] if daycare_id else None
    rows = many(REPORTS[report_type].sql, date_from, date_to, daycare_id)

    try:
        report = build_report(report_type, file_format, rows, date_from, date_to, daycare_name)
    except TooManyRowsError as e:
        raise HTTPException(
            status_code=400,
            detail=f"El PDF tendría {e.rows:,} filas. Elige una estancia, un periodo más corto o descárgalo en Excel.",
        ) from e

    return Response(
        content=report.content,
        media_type=report.media_type,
        headers={"Content-Disposition": f'attachment; filename="{report.filename}"'},
    )
