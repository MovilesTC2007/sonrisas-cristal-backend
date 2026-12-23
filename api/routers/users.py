from datetime import date
from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query

from db import many, one
from schemas import DeactivateIn, UserOut, UserProfileUpdate, UserRoleUpdate
from security import RequesterDep, UserResource, authorize, get_current_user

router = APIRouter(prefix="/users", tags=["users"], dependencies=[Depends(get_current_user)])


# Translator: user_id to UserResource
def load_user(user_id: UUID) -> UserResource:
    return UserResource(**one("get_user_resource", user_id))


@router.get("/me", response_model=UserOut)
def get_me(user_id: Annotated[UUID, Depends(get_current_user)]):
    user = one("get_user_by_id", user_id)
    return {**user, "user_id": user_id}


@router.get("/{user_id}/summary")
def user_summary(user_id: UUID, requester: RequesterDep, month: Annotated[str | None, Query(pattern=r"^\d{4}-(0[1-9]|1[0-2])$")] = None):
    authorize(requester, "get_reports", requester)
    first_day = date.fromisoformat(f"{month}-01") if month else None
    return one("report_user_summary", user_id, first_day)["report_user_summary"]


@router.get("/{user_id}")
def get_user(user_id: UUID, requester: RequesterDep):
    authorize(requester, "get_user", load_user(user_id))
    return one("get_user_by_id", user_id)


# El puesto solo lo cambia la responsable; el estado nunca se cambia aqui (ver /deactivate).
@router.put("/{user_id}")
def update_user(user_id: UUID, b: UserProfileUpdate, requester: RequesterDep):
    authorize(requester, "update_user", load_user(user_id))
    current = one("get_user_by_id", user_id)
    position_id = b.position_id if requester.role == "encargado" else current["position_id"]
    return one(
        "modify_user",
        user_id,
        current["daycare_id"],
        b.name,
        b.lastname,
        b.email,
        current["role_id"],
        position_id,
        current["is_active"],
    )


# Baja en un solo paso: desactiva, cierra turnos y deja el motivo en el historial.
@router.post("/{user_id}/deactivate")
def deactivate_user(user_id: UUID, b: DeactivateIn, requester: RequesterDep):
    authorize(requester, "deactivate_user", load_user(user_id))
    return {"user_id": one("deactivate_user", user_id, b.last_day, b.reason, requester.id)["deactivate_user"]}


@router.put("/{user_id}/role")
def update_user_role(user_id: UUID, b: UserRoleUpdate, requester: RequesterDep):
    authorize(requester, "update_user_role", load_user(user_id))
    current = one("get_user_by_id", user_id)
    return one(
        "modify_user",
        user_id,
        b.daycare_id or current["daycare_id"],
        current["name"],
        current["lastname"],
        current["email"],
        b.role_id,
        current["position_id"],
        current["is_active"],
    )


@router.get("/{user_id}/shifts")
def user_shifts(user_id: UUID, requester: RequesterDep):
    authorize(requester, "get_user", load_user(user_id))
    return many("get_user_current_shift_days", user_id)


@router.get("/{user_id}/attendance")
def user_attendance(user_id: UUID, requester: RequesterDep):
    authorize(requester, "get_user", load_user(user_id))
    return many("get_user_attendances", user_id)


@router.get("/{user_id}/attendance/details")
def user_attendance_details(
    user_id: UUID, requester: RequesterDep, date_from: Annotated[date, Query(alias="from")], date_to: Annotated[date, Query(alias="to")]
):
    authorize(requester, "get_user", load_user(user_id))
    if date_to < date_from or (date_to - date_from).days > 366:
        raise HTTPException(status_code=400, detail="Rango de fechas inválido")
    return many("get_user_attendance_details", user_id, date_from, date_to)


@router.get("/{user_id}/requests")
def user_requests(user_id: UUID, requester: RequesterDep):
    authorize(requester, "get_user", load_user(user_id))
    return many("get_user_requests", user_id)


@router.get("/{user_id}/history")
def user_history(user_id: UUID, requester: RequesterDep):
    authorize(requester, "get_user", load_user(user_id))
    return many("get_user_history", user_id)


@router.get("/{user_id}/status")
def user_last_status(user_id: UUID, requester: RequesterDep):
    authorize(requester, "get_user", load_user(user_id))
    return one("get_last_user_status", user_id)
