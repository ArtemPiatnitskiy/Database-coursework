import re
from typing import Annotated, Generic, TypeVar

from fastapi import Path, Query
from pydantic import AfterValidator, AwareDatetime, BaseModel, BeforeValidator, ConfigDict, Field

from .auth import MAX_ID

ID = Annotated[int, Field(strict=True, ge=1, le=MAX_ID)]
PathID = Annotated[int, Path(ge=1, le=MAX_ID)]
QueryID = Annotated[int | None, Query(ge=1, le=MAX_ID)]
Limit = Annotated[int, Query(ge=1, le=100)]
Offset = Annotated[int, Query(ge=0)]
Name = Annotated[str, Field(min_length=1, max_length=256, pattern=r"^[^\x00]+$")]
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
RequestText = Annotated[
    str, Field(min_length=1, max_length=2000, pattern=r"^[^\x00]+$"), AfterValidator(nonblank_name)
]


class Input(BaseModel):
    model_config = ConfigDict(extra="forbid")


class PageSlice(BaseModel, Generic[T]):
    items: list[T]
    limit: int
    offset: int


class Page(PageSlice[T], Generic[T]):
    total: int
