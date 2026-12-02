import uuid
from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field, field_validator


def normalize_isbn(value):
    if value is None or (isinstance(value, str) and not value.strip()):
        return None
    raw = str(value).replace("-", "").replace(" ", "").upper()
    if len(raw) == 13 and raw.isdigit():
        checksum = (10 - sum(int(d) * (1 if i % 2 == 0 else 3) for i, d in enumerate(raw[:12])) % 10) % 10
        if checksum == int(raw[-1]):
            return raw
    elif len(raw) == 10 and (raw[:9].isdigit() and (raw[-1].isdigit() or raw[-1] == "X")):
        checksum = sum((10 - i) * (10 if char == "X" else int(char)) for i, char in enumerate(raw))
        if checksum % 11 == 0:
            return raw
    raise ValueError("Enter a valid ISBN-10 or ISBN-13. You can also leave ISBN blank.")


class BookIn(BaseModel):
    title: str = Field(min_length=1, max_length=300)
    author: str = Field(min_length=1, max_length=200)
    category_id: Optional[uuid.UUID] = None
    category_ids: list[uuid.UUID] = Field(default_factory=list)
    book_code: Optional[str] = Field(default=None, max_length=50)
    isbn: Optional[str] = Field(default=None, max_length=20)
    description: Optional[str] = None
    cover_url: Optional[str] = None
    pdf_url: Optional[str] = None
    pages: Optional[int] = Field(default=None, ge=0)
    language: Optional[str] = Field(default="en", max_length=20)
    total_copies: int = Field(default=1, ge=0)

    @field_validator("isbn", mode="before")
    @classmethod
    def validate_isbn(cls, value):
        return normalize_isbn(value)


class BookUpdateIn(BaseModel):
    title: Optional[str] = Field(default=None, min_length=1, max_length=300)
    author: Optional[str] = Field(default=None, min_length=1, max_length=200)
    category_id: Optional[uuid.UUID] = None
    category_ids: Optional[list[uuid.UUID]] = None
    book_code: Optional[str] = Field(default=None, max_length=50)
    isbn: Optional[str] = Field(default=None, max_length=20)
    description: Optional[str] = None
    cover_url: Optional[str] = None
    pdf_url: Optional[str] = None
    pages: Optional[int] = Field(default=None, ge=0)
    language: Optional[str] = Field(default=None, max_length=20)
    total_copies: Optional[int] = Field(default=None, ge=0)

    @field_validator("isbn", mode="before")
    @classmethod
    def validate_isbn(cls, value):
        return normalize_isbn(value)


class BookOut(BaseModel):
    id: uuid.UUID
    category_id: Optional[uuid.UUID] = None
    category_name: Optional[str] = None
    category_names: list[str] = Field(default_factory=list)
    category_ids: list[str] = Field(default_factory=list)
    title: str
    author: str
    book_code: Optional[str] = None
    isbn: Optional[str] = None
    description: Optional[str] = None
    cover_url: Optional[str] = None
    pdf_url: Optional[str] = None
    pages: Optional[int] = None
    language: Optional[str] = None
    total_copies: int
    available_copies: int
    created_at: datetime
    copy_ids: Optional[list] = None

    model_config = {"from_attributes": True}


class BookListOut(BaseModel):
    items: list[BookOut]
    total: int
    page: int
    size: int
