from uuid import UUID

from fastapi import APIRouter, Depends

from db import many, one
from security import get_current_user

router = APIRouter(tags=["catalog"], dependencies=[Depends(get_current_user)])


# Catalogo para elegir el rol al crear una invitacion (staff / encargado).
@router.get("/roles")
def get_roles():
    return many("get_roles")


@router.get("/roles/{role_id}")
def get_role(role_id: UUID):
    return one("get_roles_description", role_id)


@router.get("/positions/{position_id}")
def get_position(position_id: UUID):
    return one("get_position_description", position_id)


@router.get("/positions")
def get_positions():
    return many("get_positions")
