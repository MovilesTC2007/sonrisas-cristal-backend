# RULES BY ROLES
# 'director', 'encargado', 'staff'

# USERS

# get_user: allowed for directors, the encargado of the user's daycare, or the user themself
allow(requester: Requester, "get_user", user: UserResource) if
    requester.role = "director"
    or (requester.role = "encargado" and user.daycare_id = requester.daycare_id)
    or requester.id = user.user_id;

# update_user: for encargados of the same daycare or the user itself, it only includes profile (name/lastname/email/position/is_active)
allow(requester: Requester, "update_user", user: UserResource) if
    (requester.role = "encargado" and user.daycare_id = requester.daycare_id)
    or requester.id = user.user_id;

# update_user_role: only the director can assign roles like new encargados
allow(requester: Requester, "update_user_role", _user: UserResource) if
    requester.role = "director";

# deactivate_user: only the encargado of the same daycare, and only for staff (RF-11)
allow(requester: Requester, "deactivate_user", user: UserResource) if
    requester.role = "encargado"
    and user.role = "staff"
    and requester.daycare_id = user.daycare_id;

# transfer_personnel: only applicable to staff by a director or encargado from the same daycare
allow(requester: Requester, "transfer_personnel", user: UserResource) if
    user.role = "staff"
    and (
        requester.role = "director"
        or (requester.role = "encargado" and requester.daycare_id = user.daycare_id)
    );


# DAYCARE

# create_daycare: only director
allow(requester: Requester, "create_daycare", _resource: Requester) if
    requester.role = "director";

# list_daycares: directors use the global directory and encargados need the catalog to select a transfer destination.
allow(requester: Requester, "list_daycares", _resource: Requester) if
    requester.role = "director"
    or requester.role = "encargado";

# get_daycare: allowed for members of the same daycare, or any director
allow(requester: Requester, "get_daycare", daycare: DaycareResource) if
    requester.daycare_id = daycare.daycare_id
    or requester.role = "director";

# get_daycare_information: allowed for directors or the encargado of the same daycare
allow(requester: Requester, "get_daycare_information", daycare: DaycareResource) if
    (requester.role = "encargado" and requester.daycare_id = daycare.daycare_id)
    or requester.role = "director";

# get_transfer_destination_areas: catalog of area in or outside their daycares to transfer users
allow(requester: Requester, "get_transfer_destination_areas", _daycare: DaycareResource) if
    requester.role = "director"
    or requester.role = "encargado";

# update_daycare: only for the encargado of the same daycare
allow(requester: Requester, "update_daycare", daycare: DaycareResource) if
    requester.role = "encargado" and requester.daycare_id = daycare.daycare_id;


# AREAS

# get_area: allowed for directors or members of the same daycare
allow(requester: Requester, "get_area", area: AreaResource) if
    requester.role = "director"
    or requester.daycare_id = area.daycare_id;

# alter_areas: allowed only for the encargado of the same daycare
allow(requester: Requester, "alter_areas", area: AreaResource) if
    requester.role = "encargado" and requester.daycare_id = area.daycare_id;

# get_area_information: allowed for directors or the encargado of the same daycare
allow(requester: Requester, "get_area_information", area: AreaResource) if
    requester.role = "director"
    or (requester.role = "encargado" and requester.daycare_id = area.daycare_id);


# INVITATION CODE

# create invitation: encargado invites staff to its daycare
allow(requester: Requester, "create_invitation", invitation: InvitationCodeResource) if
    requester.role = "encargado" and requester.daycare_id = invitation.daycare_id and invitation.role = "staff";

# or if the director invites new encargado
allow(requester: Requester, "create_invitation", invitation: InvitationCodeResource) if
    requester.role = "director" and invitation.role = "encargado";


# REQUEST

# get_request: allowed for directors, the encargado of the same daycare, or the user who made it
allow(requester: Requester, "get_request", request: RequestResource) if
    requester.role = "director"
    or (requester.role = "encargado" and requester.daycare_id = request.daycare_id)
    or requester.id = request.user_id;

# create_request: allowed only for staff, on their own behalf
allow(requester: Requester, "create_request", request: RequestResource) if
    requester.role = "staff" and requester.id = request.user_id;

# resolve_request: director or encagado approves/rejects an existing request
allow(requester: Requester, "resolve_request", request: RequestResource) if
    requester.role = "director"
    or (requester.role = "encargado" and requester.daycare_id = request.daycare_id);


# SHIFT

# get_shift: allowed for directors, the encargado of the same daycare, or the assigned employee
allow(requester: Requester, "get_shift", shift: ShiftResource) if
    requester.role = "director"
    or (requester.role = "encargado" and requester.daycare_id = shift.daycare_id)
    or requester.id = shift.user_id;

# alter_shifts: allowed only for the encargado of the same daycare
allow(requester: Requester, "alter_shifts", shift: ShiftResource) if
    requester.role = "encargado" and requester.daycare_id = shift.daycare_id;


# ATTENDANCE

# create_attendance: allowed for the encargado of the same daycare or the same employee
allow(requester: Requester, "create_attendance", attendance: AttendanceResource) if
    (requester.role = "encargado" and requester.daycare_id = attendance.daycare_id)
    or requester.id = attendance.user_id;

# update_attendance: allowed only for the encargado of the same daycare
allow(requester: Requester, "update_attendance", attendance: AttendanceResource) if
    requester.role = "encargado" and requester.daycare_id = attendance.daycare_id;


# PERSONNEL HISTORY

# create_history: encargado of daycare
allow(requester: Requester, "create_history", history: HistoryResource) if
    requester.role = "encargado" and requester.daycare_id = history.daycare_id;

# get_history: allowed for directors, the encargado of the same daycare or the same employee
allow(requester: Requester, "get_history", history: HistoryResource) if
    requester.role = "director"
    or (requester.role = "encargado" and requester.daycare_id = history.daycare_id)
    or requester.id = history.user_id;

# update_history: allowed only for the encargado of the same daycare
allow(requester: Requester, "update_history", history: HistoryResource) if
    requester.role = "encargado" and requester.daycare_id = history.daycare_id;

# REPORTS

# get_reports: director gets a complete report of the daycares
allow(requester: Requester, "get_reports", _resource: Requester) if
    requester.role = "director";
