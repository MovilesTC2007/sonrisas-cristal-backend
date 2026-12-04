from uuid import UUID

from fastapi import APIRouter, Depends

from db import one
from schemas import AttendanceIn, AttendanceUpdate, CheckOutIn, IncidenceIn
from security import AttendanceResource, Requester, RequesterDep, UserResource, authorize, get_current_user

router = APIRouter(prefix="/attendance", tags=["attendance"], dependencies=[Depends(get_current_user)])


# Translator: attendance_id to AttendanceResource
def load_attendance(attendance_id: UUID) -> AttendanceResource:
    return AttendanceResource(**one("get_attendance_resource", attendance_id))


def _authorize_for_user(requester: Requester, action: str, user_id: UUID) -> None:
    target = UserResource(**one("get_user_resource", user_id))
    authorize(requester, action, AttendanceResource(user_id=user_id, daycare_id=target.daycare_id))


# El turno, la fecha y el estado los resuelve add_attendance. Solo la responsable puede
# fijar el estado; al empleado se le calcula con su hora de entrada.
@router.post("", status_code=201)
def create_attendance(b: AttendanceIn, requester: RequesterDep):
    _authorize_for_user(requester, "create_attendance", b.user_id)
    trusted = requester.role == "encargado"
    return one(
        "add_attendance",
        b.user_id,
        b.shift_id,
        b.attendance_date,
        b.check_in,
        b.status,
        b.notes,
        requester.id,
        b.uuid,
        trusted,
        b.location_review,
    )


@router.post("/checkout")
def register_checkout(b: CheckOutIn, requester: RequesterDep):
    _authorize_for_user(requester, "create_attendance", b.user_id)
    return one("register_checkout", b.user_id, b.attendance_date, b.check_out)


@router.post("/incidence", status_code=201)
def register_incidence(b: IncidenceIn, requester: RequesterDep):
    _authorize_for_user(requester, "update_attendance", b.user_id)
    return one("register_incidence", b.user_id, b.type, b.arrival_time, b.category, b.notes, requester.id)


@router.get("/{attendance_id}")
def get_attendance(attendance_id: UUID, requester: RequesterDep):
    authorize(requester, "update_attendance", load_attendance(attendance_id))
    return one("get_attendance_by_id", attendance_id)


@router.put("/{attendance_id}")
def update_attendance(attendance_id: UUID, b: AttendanceUpdate, requester: RequesterDep):
    authorize(requester, "update_attendance", load_attendance(attendance_id))
    return one("modify_attendance", attendance_id, b.check_in, b.check_out, b.status, b.notes)
