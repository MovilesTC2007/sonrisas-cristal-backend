from datetime import date, datetime, time
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field, model_validator

RequestType = Literal["Vacation", "Sick Leave", "Personal Leave"]
RequestStatus = Literal["Pending", "Approved", "Rejected"]
RequestResolution = Literal["Approved", "Rejected"]
AttendanceStatus = Literal["Attended", "Late", "Absent", "Left Early"]
IncidenceType = Literal["absence", "delay", "incident"]
# Motivos de baja (RF-23). El traslado no es baja: tiene su propio endpoint.
DeactivationReason = Literal["Renuncia", "Término de contrato", "Despido", "Abandono de trabajo", "Otro"]


class Token(BaseModel):
    access_token: str
    token_type: str = "bearer"


class LoginIn(BaseModel):
    email: str = Field(max_length=99)
    password: str = Field(min_length=1, max_length=200)


class UserOut(BaseModel):
    user_id: UUID
    daycare_id: UUID
    name: str
    lastname: str
    email: str
    role_id: UUID | None = None
    position_id: UUID | None = None
    is_active: bool
    updated_at: datetime


class LoginOut(Token):
    user: UserOut


class RedeemIn(BaseModel):
    code: str = Field(min_length=1, max_length=6)
    email: str = Field(max_length=99)
    password: str = Field(min_length=8, max_length=200)
    # Sin aceptar el aviso de privacidad no se crea la cuenta (RF-15, RNFS-04).
    privacy_accepted: Literal[True]


class InvitationIn(BaseModel):
    daycare_id: UUID
    role_id: UUID
    position_id: UUID | None = None
    name: str = Field(min_length=1, max_length=100)
    lastname: str = Field(min_length=1, max_length=100)


# Sin rol, estancia ni estado: cambiarlos es sensible y va por /role y /deactivate.
class UserProfileUpdate(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    lastname: str = Field(min_length=1, max_length=100)
    email: str = Field(max_length=99)
    position_id: UUID | None = None


class UserRoleUpdate(BaseModel):
    role_id: UUID
    daycare_id: UUID | None = None


class DeactivateIn(BaseModel):
    last_day: date
    reason: DeactivationReason


class TransferIn(BaseModel):
    user_id: UUID
    destination_daycare_id: UUID
    destination_area_id: UUID


class DaycareIn(BaseModel):
    name: str = Field(min_length=1, max_length=200)
    address: str = Field(min_length=1, max_length=300)
    # Minutos de retraso que separan a tiempo / retardo menor / retardo mayor / falta (RF-06).
    low_delay: int = Field(ge=0, le=240)
    medium_delay: int = Field(ge=0, le=240)
    absence: int = Field(ge=0, le=240)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    geofence_radius_meters: int | None = Field(default=None, gt=0, le=5000)

    @model_validator(mode="after")
    def thresholds_in_order(self):
        if not self.low_delay <= self.medium_delay <= self.absence:
            raise ValueError("Los minutos deben ir en orden: retardo menor ≤ retardo mayor ≤ falta")
        return self


class AreaCreate(BaseModel):
    daycare_id: UUID
    name: str = Field(min_length=1, max_length=100)
    minimum_active_staff: int = Field(ge=0)


class AreaUpdate(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    minimum_active_staff: int = Field(ge=0)


# Sin status/resolved_*: toda solicitud nace Pending y solo se resuelve con RequestResolve.
class RequestIn(BaseModel):
    user_id: UUID
    type: RequestType
    request_date: datetime | None = None
    notes: str | None = Field(default=None, max_length=1000)


class RequestResolve(BaseModel):
    status: RequestResolution
    notes: str | None = Field(default=None, max_length=1000)


class ShiftIn(BaseModel):
    user_id: UUID
    area_id: UUID
    entry_hour: time
    exit_hour: time
    workday: int = Field(ge=0, le=6)  # 0 = domingo ... 6 = sabado
    valid_from: date | None = None
    valid_until: date | None = None
    is_active: bool = False
    request_id: UUID | None = None


# registered_by no viene del cliente: siempre es quien hace la peticion (RF-09).
class AttendanceIn(BaseModel):
    user_id: UUID
    shift_id: UUID | None = None  # sin turno, el servidor usa el del dia
    attendance_date: date | None = None
    check_in: datetime | None = None  # sin hora, se usa la del servidor (RF-03)
    status: AttendanceStatus | None = None  # solo la responsable puede fijarlo
    notes: str | None = Field(default=None, max_length=1000)
    uuid: str = Field(min_length=1, max_length=64)  # generado en el telefono: la sincronizacion offline no duplica
    location_review: bool = False  # fuera del radio de la estancia o sin ubicacion verificable


class CheckOutIn(BaseModel):
    user_id: UUID
    attendance_date: date | None = None
    check_out: datetime | None = None  # sin hora, se usa la del servidor


class IncidenceIn(BaseModel):
    user_id: UUID
    type: IncidenceType
    arrival_time: time | None = None  # requerida para retardo
    category: str | None = Field(default=None, max_length=100)
    notes: str | None = Field(default=None, max_length=1000)


class AttendanceUpdate(BaseModel):
    check_in: datetime | None = None
    check_out: datetime | None = None
    status: AttendanceStatus | None = None  # sin estado se recalcula con la hora de entrada
    notes: str | None = Field(default=None, max_length=1000)


# changed_by no viene del cliente: siempre es quien hace la peticion.
class HistoryIn(BaseModel):
    user_id: UUID
    action: str = Field(min_length=1, max_length=100)
    action_date: date
    notes: str | None = Field(default=None, max_length=1000)


class HistoryUpdate(BaseModel):
    action: str = Field(min_length=1, max_length=100)
    action_date: date
    notes: str | None = Field(default=None, max_length=1000)
