import re
from typing import Annotated, Generic, Literal, TypeVar

from fastapi import Path, Query
from pydantic import AfterValidator, AwareDatetime, BaseModel, BeforeValidator, ConfigDict, Field

from .auth import MAX_ID

ID = Annotated[int, Field(strict=True, ge=1, le=MAX_ID)]
PathID = Annotated[int, Path(ge=1, le=MAX_ID)]
QueryID = Annotated[int | None, Query(ge=1, le=MAX_ID)]
Limit = Annotated[int, Query(ge=1, le=100)]
Offset = Annotated[int, Query(ge=0)]
Name = Annotated[str, Field(min_length=1, max_length=256, pattern=r"^[^\x00]+$")]
AdminRole = Literal["project_admin", "system_admin", "superadmin"]
T = TypeVar("T")


def rfc3339(value):
    if not isinstance(value, str) or re.fullmatch(
        r"\d{4}-\d{2}-\d{2}[Tt]\d{2}:\d{2}:\d{2}(\.\d+)?([Zz]|[+-]\d{2}:\d{2})", value,
    ) is None:
        raise ValueError("Ожидается RFC 3339 с часовым поясом")
    return value


Timestamp = Annotated[AwareDatetime, BeforeValidator(rfc3339)]


def nonblank_name(value: str) -> str:
    if not value.strip():
        raise ValueError("Добавьте хотя бы один непробельный символ")
    return value


InputName = Annotated[Name, AfterValidator(nonblank_name)]


class Input(BaseModel):
    model_config = ConfigDict(extra="forbid")


class EmployeeInput(Input):
    full_name: InputName


class ProjectInput(Input):
    name: InputName


class MemberInput(Input):
    employee_id: ID


class AdminInput(Input):
    employee_id: ID
    admin_role: AdminRole
    project_id: ID | None = None


class Employee(BaseModel):
    employee_id: ID
    full_name: Name


class Project(BaseModel):
    project_id: ID
    name: Name


class Member(BaseModel):
    member_id: ID
    project_id: ID
    employee_id: ID


class MemberListItem(Member):
    full_name: Name


class AdminAssignment(BaseModel):
    admin_assignment_id: ID
    employee_id: ID
    admin_role: AdminRole
    project_id: ID | None
    assigned_at: AwareDatetime


class AdminAssignmentListItem(AdminAssignment):
    full_name: Name
    project_name: Name | None


class PageSlice(BaseModel, Generic[T]):
    items: list[T]
    limit: int
    offset: int


class Page(PageSlice[T], Generic[T]):
    total: int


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


class ProjectAdministration(BaseModel):
    project_id: ID
    project_name: Name
    member_count: int
    project_admin_count: int
    members_per_project_admin: float | None
