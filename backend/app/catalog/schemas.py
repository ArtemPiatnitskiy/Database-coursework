from typing import Annotated, Literal

from pydantic import BaseModel, Field, field_validator

from ..core.schemas import ID, Input, InputName, RequestText


class DocumentInput(Input):
    name: InputName


class PermissionInput(Input):
    document_id: ID
    operation_id: ID


class RoleInput(Input):
    name: InputName
    permission_ids: Annotated[list[ID], Field(json_schema_extra={"uniqueItems": True})]
    basis: RequestText

    @field_validator("permission_ids")
    @classmethod
    def unique_permissions(cls, values: list[int]) -> list[int]:
        if len(set(values)) != len(values):
            raise ValueError("ID разрешений не должны повторяться")
        return values


class DocumentMetadata(BaseModel):
    document_id: ID
    project_id: ID
    name: str


class Operation(BaseModel):
    operation_id: ID
    name: Literal["read", "edit"]


class Permission(BaseModel):
    permission_id: ID
    project_id: ID
    document_id: ID
    operation_id: ID


class PermissionListItem(Permission):
    document_name: str
    operation_name: str


class ProjectRole(BaseModel):
    role_id: ID
    project_id: ID
    name: str
    permission_ids: list[ID]


class RoleListItem(ProjectRole):
    permissions: list[PermissionListItem]
