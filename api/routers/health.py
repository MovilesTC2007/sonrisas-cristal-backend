import logging

import psycopg
from fastapi import APIRouter, HTTPException

from db import DATABASE_URL

logger = logging.getLogger(__name__)
router = APIRouter(tags=["health"])


@router.get("/")
def read_root():
    return {"Hello": "World"}


@router.get("/health/db")
def health_db():
    try:
        with psycopg.connect(DATABASE_URL, connect_timeout=5) as conn, conn.cursor() as cur:
            cur.execute("SELECT 1")
            cur.fetchone()
        return {"status": "ok"}
    except psycopg.Error:
        logger.exception("health_db: database unreachable")
        raise HTTPException(status_code=503, detail="database unreachable") from None


REQUIRED_FUNCTIONS = [
    "get_roles_description",
    "get_roles",
    "get_position_description",
    "get_positions",
    "get_transfer_daycares",
    "get_all_daycares",
    "generate_invitation_code",
    "redeem_invitation_code",
    "get_area_by_id",
    "get_daycare_areas",
    "add_area",
    "modify_area",
    "get_daycare_by_id",
    "add_daycare",
    "modify_daycare",
    "get_active_personnel",
    "get_user_by_id",
    "get_area_personnel",
    "modify_user",
    "transfer_personnel",
    "authenticate",
    "add_user",
    "get_request_by_id",
    "get_user_requests",
    "add_request",
    "modify_shift",
    "add_shift",
    "get_shift_data_by_id",
    "get_user_current_shift_days",
    "get_users_in_shift_by_daycare",
    "get_users_in_day_by_daycare",
    "get_daycare_dashboard_staffing",
    "get_user_attendances",
    "get_attendance_by_id",
    "add_attendance",
    "modify_attendance",
    "get_attendance_in_daycare_by_current_shift",
    "get_attendance_in_daycare_by_day",
    "get_user_attendance_details",
    "get_daycare_attendance_details",
    "add_personnel_history",
    "modify_personnel_history",
    "get_personnel_history_by_id",
    "get_user_history",
    "get_last_user_status",
    "get_daycare_personnel_history",
    "local_today",
    "shift_for_day",
    "classify_arrival",
    "register_checkout",
    "register_incidence",
    "deactivate_user",
    "report_person_days",
    "report_overview",
    "report_daycares",
    "report_statistics",
    "report_history",
    "report_daycare_summary",
    "report_user_summary",
    "report_export_attendance",
    "report_export_incidents",
    "report_export_turnover",
    "report_export_movements",
    "report_export_coverage",
]


@router.get("/health/endpoints")
def health_endpoints():
    try:
        with psycopg.connect(DATABASE_URL, connect_timeout=5) as conn, conn.cursor() as cur:
            cur.execute(
                "SELECT proname FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public' AND proname = ANY(%s)",
                (REQUIRED_FUNCTIONS,),
            )
            found = {r[0] for r in cur.fetchall()}
        missing = sorted(set(REQUIRED_FUNCTIONS) - found)
        if missing:
            logger.error("health_endpoints: missing functions: %s", missing)
            raise HTTPException(status_code=503, detail="missing required database functions")
        return {"status": "ok"}
    except psycopg.Error:
        logger.exception("health_endpoints: database error")
        raise HTTPException(status_code=503, detail="endpoints check failed") from None
