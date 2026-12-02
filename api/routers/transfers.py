from fastapi import APIRouter, Depends

from db import one
from schemas import TransferIn
from security import RequesterDep, UserResource, authorize, get_current_user

router = APIRouter(prefix="/transfers", tags=["transfers"], dependencies=[Depends(get_current_user)])


@router.post("")
def transfer_personnel(body: TransferIn, requester: RequesterDep):
    target = UserResource(**one("get_user_resource", body.user_id))
    authorize(requester, "transfer_personnel", target)
    return one(
        "transfer_personnel",
        body.user_id,
        target.daycare_id,
        body.destination_daycare_id,
        body.destination_area_id,
        requester.id,
    )
