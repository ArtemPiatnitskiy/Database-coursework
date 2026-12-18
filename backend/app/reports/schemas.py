from pydantic import BaseModel, NonNegativeInt

from ..core.schemas import ID, Name


class ProjectAdministration(BaseModel):
    project_id: ID
    project_name: Name
    member_count: int
    project_admin_count: int
    members_per_project_admin: float | None


class RoleUsage(BaseModel):
    project_id: ID
    project_name: Name
    role_id: ID
    role_name: Name
    read_documents: NonNegativeInt
    edit_documents: NonNegativeInt
    accessible_documents: NonNegativeInt
