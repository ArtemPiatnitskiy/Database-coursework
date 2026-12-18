from typing import Literal

from pydantic import AwareDatetime, BaseModel

from ..administration.schemas import AdminRole
from ..core.schemas import ID


class AdminHistoryItem(BaseModel):
    audit_id: ID
    changed_at: AwareDatetime
    actor_employee_id: ID
    actor_full_name: str | None
    action: Literal["grant", "revoke"]
    employee_id: ID
    full_name: str | None
    admin_role_code: AdminRole
    project_id: ID | None
    project_name: str | None
