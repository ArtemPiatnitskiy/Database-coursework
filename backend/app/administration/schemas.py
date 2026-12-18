from typing import Literal

from pydantic import AwareDatetime, BaseModel

from ..core.schemas import ID, Input, InputName, Name


AdminRole = Literal["project_admin", "system_admin", "superadmin"]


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
