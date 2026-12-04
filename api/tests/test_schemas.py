# Validaciones de entrada que protegen reglas de negocio antes de llegar a la base.

import uuid

import pytest
from pydantic import ValidationError

from schemas import AttendanceIn, DaycareIn, DeactivateIn, RedeemIn, UserProfileUpdate


def daycare(**overrides):
    data = {"name": "Estancia", "address": "Calle 1", "low_delay": 5, "medium_delay": 15, "absence": 30}
    return DaycareIn(**(data | overrides))


def test_daycare_thresholds_in_order_are_valid():
    assert daycare().absence == 30


def test_daycare_thresholds_out_of_order_are_rejected():
    with pytest.raises(ValidationError):
        daycare(low_delay=20, medium_delay=15)
    with pytest.raises(ValidationError):
        daycare(medium_delay=40, absence=30)


def test_attendance_shift_and_time_are_optional():
    body = AttendanceIn(user_id=uuid.uuid4(), uuid="abc")
    assert body.shift_id is None and body.check_in is None and body.location_review is False


def test_redeem_requires_privacy_acceptance():
    with pytest.raises(ValidationError):
        RedeemIn(code="ABC123", email="a@b.com", password="Test1234!", privacy_accepted=False)
    assert RedeemIn(code="ABC123", email="a@b.com", password="Test1234!", privacy_accepted=True)


def test_deactivation_reason_must_come_from_the_list():
    with pytest.raises(ValidationError):
        DeactivateIn(last_day="2026-12-01", reason="Me cayó mal")


def test_profile_update_cannot_change_active_state():
    assert "is_active" not in UserProfileUpdate.model_fields
