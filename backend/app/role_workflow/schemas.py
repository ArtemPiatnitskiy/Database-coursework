from typing import Literal

from pydantic import AwareDatetime, BaseModel, model_validator

from ..core.schemas import ID, Input, RequestText


Decision = Literal["approved", "rejected"]


RequestStatus = Literal["pending", "approved", "rejected", "cancelled"]


class EditRequestInput(Input):
    reason: RequestText | None


class RoleRequestInput(Input):
    project_id: ID
    role_id: ID
    reason: RequestText | None = None


class GrantInput(Input):
    project_id: ID
    member_id: ID
    role_id: ID
    basis: RequestText


class DecisionInput(Input):
    decision: Decision
    comment: RequestText | None = None

    @model_validator(mode="after")
    def require_rejection_comment(self):
        if self.decision == "rejected" and self.comment is None:
            raise ValueError("Укажите причину отказа")
        return self


class MemberRole(BaseModel):
    employee_id: ID
    full_name: str
    role_name: str
    project_name: str


class RoleRequest(MemberRole):
    request_id: ID
    project_id: ID
    member_id: ID
    role_id: ID
    status: RequestStatus
    submitted_at: AwareDatetime
    updated_at: AwareDatetime | None
    cancelled_at: AwareDatetime | None
    reason: str | None
    decided_at: AwareDatetime | None
    decided_by_employee_id: ID | None
    decided_by_name: str | None
    comment: str | None


class RoleAssignment(MemberRole):
    assignment_id: ID
    project_id: ID
    member_id: ID
    role_id: ID
    assigned_at: AwareDatetime
    source_request_id: ID | None


class DecisionResult(BaseModel):
    request: RoleRequest
    assignment: RoleAssignment | None
