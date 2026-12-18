from typing import Annotated, Literal

from pydantic import BaseModel, Field

from ..core.schemas import ID, Input


class ContentInput(Input):
    content: Annotated[str, Field(pattern=r"^[^\x00]*$")]


class DocumentContent(BaseModel):
    document_id: ID
    content: str


class EffectivePermission(BaseModel):
    project_name: str
    document_name: str
    project_id: ID
    document_id: ID
    operation: Literal["read", "edit"]
