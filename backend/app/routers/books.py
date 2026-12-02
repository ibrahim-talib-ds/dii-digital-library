import math
import uuid
import ipaddress
import json
import socket
import secrets
from urllib.parse import urlsplit
from datetime import datetime, timezone
from typing import Annotated, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
import httpx
from fastapi.responses import Response, StreamingResponse
from sqlalchemy import or_, func, text
from sqlmodel import Session, select

from app.config import settings
from app.database import get_session
from app.models import Book, Category, SavedBook
from app.schemas import BookIn, BookUpdateIn, BookOut, BookListOut
from app.schemas.book import normalize_isbn
from app.auth.deps import CurrentUser, StaffUser, AdminUser


router = APIRouter(prefix="/books", tags=["books"])


# ═══════════════════════════════════════════════════════════════
# helpers
# ═══════════════════════════════════════════════════════════════
def _to_out(book: Book, cat_name: Optional[str], category_names: Optional[list[str]] = None) -> BookOut:
    out = BookOut.model_validate(book)
    out.category_name = cat_name
    out.category_ids = [str(x) for x in (book.category_ids or ([book.category_id] if book.category_id else []))]
    out.category_names = category_names or ([cat_name] if cat_name else [])
    return out


def _fetch_categories(session: Session, ids: list[uuid.UUID]) -> dict[uuid.UUID, str]:
    if not ids:
        return {}
    rows = session.exec(
        select(Category.id, Category.name).where(Category.id.in_(ids))
    ).all()
    return {row[0]: row[1] for row in rows}


# ═══════════════════════════════════════════════════════════════
# GET /books — search + filter + paginate
# ═══════════════════════════════════════════════════════════════
@router.get("", response_model=BookListOut)
def list_books(
    session: Annotated[Session, Depends(get_session)],
    _user: CurrentUser,
    search: Optional[str] = Query(default=None, min_length=1, max_length=120),
    category: Optional[uuid.UUID] = Query(default=None),
    available: Optional[bool] = Query(default=None),
    page: int = Query(default=1, ge=1),
    size: int = Query(default=20, ge=1, le=100),
):
    stmt = select(Book).where(Book.deleted_at.is_(None))

    if search:
        like = f"%{search.lower()}%"
        # Match category name via subquery on Category
        cat_ids = session.exec(
            select(Category.id).where(func.lower(Category.name).like(like))
        ).all()

        conditions = [
            func.lower(Book.title).like(like),
            func.lower(Book.author).like(like),
            func.lower(Book.book_code).like(like),
            func.coalesce(func.lower(Book.isbn), '').like(like),
            func.coalesce(func.lower(Book.description), '').like(like),
        ]
        if cat_ids:
            category_filter_ids = [str(cid) for cid in cat_ids]
            conditions.append(or_(
                Book.category_id.in_(cat_ids),
                text("category_ids ?| string_to_array(:category_search_ids, ',')")
                    .params(category_search_ids=','.join(category_filter_ids)),
            ))

        stmt = stmt.where(or_(*conditions))

    if category:
        stmt = stmt.where(or_(Book.category_id == category, text("category_ids @> CAST(:category_filter AS jsonb)").params(category_filter=json.dumps([str(category)]))))

    if available is True:
        stmt = stmt.where(Book.available_copies > 0)

    # total count
    total = session.exec(
        select(func.count()).select_from(stmt.subquery())
    ).one()

    stmt = stmt.order_by(Book.title).offset((page - 1) * size).limit(size)
    books = session.exec(stmt).all()

    all_category_ids = list(dict.fromkeys(
        str(cid) for b in books for cid in (b.category_ids or ([b.category_id] if b.category_id else []))
    ))
    cat_map = _fetch_categories(session, [uuid.UUID(cid) for cid in all_category_ids])
    items = [_to_out(b, cat_map.get(b.category_id), [cat_map[cid] for cid in [uuid.UUID(str(x)) for x in (b.category_ids or ([b.category_id] if b.category_id else []))] if cid in cat_map]) for b in books]

    return BookListOut(items=items, total=total, page=page, size=size)


# ═══════════════════════════════════════════════════════════════
# GET /books/{id}
# ═══════════════════════════════════════════════════════════════
# ═══════════════════════════════════════════════════════════════
# GET /books/lookup-isbn — fetch book info from Google Books


# ═══════════════════════════════════════════════════════════════
# GET /books/lookup-isbn — fetch book info from Google Books
# ═══════════════════════════════════════════════════════════════


# ═══════════════════════════════════════════════════════════════
# AI helper — generates a short book description using Groq
# ═══════════════════════════════════════════════════════════════
async def _generate_description_with_groq(
    title: str | None,
    author: str | None,
    pages: int | None,
) -> str | None:
    if not title:
        return None
    if not settings.groq_api_key:
        return None

    prompt = (
        f"Write a short, professional 2-sentence description "
        f"(max 200 characters) for the book titled '{title}'"
        f"{', by ' + author if author else ''}"
        f"{f', {pages} pages' if pages else ''}. "
        f"Be factual and concise. Do not use quotes or markdown."
    )

    try:
        async with httpx.AsyncClient(timeout=15.0) as client:
            r = await client.post(
                "https://api.groq.com/openai/v1/chat/completions",
                headers={
                    "Authorization": f"Bearer {settings.groq_api_key}",
                    "Content-Type": "application/json",
                },
                json={
                    "model": "llama-3.1-8b-instant",
                    "messages": [
                        {"role": "system", "content": "You are a librarian. You write short, factual book descriptions."},
                        {"role": "user", "content": prompt},
                    ],
                    "temperature": 0.5,
                    "max_tokens": 120,
                },
            )
            if r.status_code == 200:
                data = r.json()
                text = data["choices"][0]["message"]["content"].strip()
                # trim to 250 chars max
                return text[:250]
    except Exception:
        pass
    return None


@router.get("/lookup-isbn")
async def lookup_isbn(
    isbn: str,
    _user: CurrentUser,
):
    try:
        isbn = normalize_isbn(isbn)
    except ValueError as exc:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, str(exc))

    # Try Google Books FIRST (more reliable for modern ISBNs)
    try:
        async with httpx.AsyncClient(timeout=8.0) as client:
            r = await client.get(
                f"https://www.googleapis.com/books/v1/volumes?q=isbn:{isbn}"
            )
            if r.status_code == 200:
                data = r.json()
                items = data.get("items", [])
                if items:
                    info = items[0].get("volumeInfo", {})
                    links = info.get("imageLinks", {})
                    cover = links.get("thumbnail") or links.get("smallThumbnail")
                    if cover:
                        cover = cover.replace("http://", "https://")
                    
                    desc = info.get("description")
                    if desc:
                        desc = desc[:800] + ("..." if len(desc) > 800 else "")
                    
                    return {
                        "title":       info.get("title"),
                        "subtitle":    info.get("subtitle"),
                        "author":      ", ".join(info.get("authors", [])) or None,
                        "publisher":   info.get("publisher"),
                        "published":   info.get("publishedDate"),
                        "pages":       info.get("pageCount"),
                        "language":    info.get("language"),
                        "isbn":        isbn,
                        "description": desc,
                        "cover_url":   cover,
                        "categories":  info.get("categories", []),
                    }
    except Exception:
        pass

    # Fallback to Open Library if Google Books fails
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            r = await client.get(
                f"https://openlibrary.org/isbn/{isbn}.json",
                follow_redirects=True,
            )
            if r.status_code == 200:
                data = r.json()
                
                author = None
                authors = data.get("authors", [])
                if authors:
                    akey = authors[0].get("key")
                    if akey:
                        ar = await client.get(f"https://openlibrary.org{akey}.json")
                        if ar.status_code == 200:
                            author = ar.json().get("name")
                
                if not author:
                    author = data.get("by_statement")
                
                cover = None
                covers = data.get("covers", [])
                if covers:
                    cover = f"https://covers.openlibrary.org/b/id/{covers[0]}-L.jpg"
                
                desc = data.get("description")
                if isinstance(desc, dict):
                    desc = desc.get("value")
                if desc:
                    desc = desc[:800] + ("..." if len(desc) > 800 else "")
                
                return {
                    "title":       data.get("title"),
                    "subtitle":    data.get("subtitle"),
                    "author":      author,
                    "publisher":   (data.get("publishers") or [None])[0],
                    "published":   data.get("publish_date"),
                    "pages":       data.get("number_of_pages"),
                    "language":    (data.get("languages") or [{}])[0].get("key", "").split("/")[-1] if data.get("languages") else None,
                    "isbn":        isbn,
                    "description": desc or await _generate_description_with_groq(
                        data.get("title"), author, data.get("number_of_pages")
                    ),
                    "cover_url":   cover,
                    "categories":  data.get("subjects", [])[:5],
                }
    except Exception:
        pass

    raise HTTPException(status.HTTP_404_NOT_FOUND,
                        "Book not found for this ISBN. Try another ISBN or type the details manually.")


@router.get("/proxy-pdf")
async def proxy_pdf(
    url: str,
    request: Request,
    _user: CurrentUser,
):
    """Authenticated, range-aware PDF proxy for the in-app reader.

    The browser only contacts our API (same CORS policy as the rest of the
    library). The upstream host is validated before the server makes a request.
    """
    parsed = urlsplit(url)
    if parsed.scheme != "https" or not parsed.hostname:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Only HTTPS PDF URLs are allowed")

    host = parsed.hostname.lower()
    if host == "localhost" or host.endswith((".localhost", ".local")):
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Local addresses are not allowed")

    try:
        addresses = socket.getaddrinfo(host, parsed.port or 443, type=socket.SOCK_STREAM)
        if not addresses or any(
            not ipaddress.ip_address(item[4][0]).is_global for item in addresses
        ):
            raise HTTPException(status.HTTP_400_BAD_REQUEST, "Private network addresses are not allowed")
    except HTTPException:
        raise
    except (OSError, ValueError):
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Could not validate PDF host")

    max_bytes = 100 * 1024 * 1024
    upstream_headers = {"Accept": "application/pdf,application/octet-stream;q=0.9", "Accept-Encoding": "identity"}
    range_header = request.headers.get("range")
    if range_header:
        upstream_headers["Range"] = range_header

    client = httpx.AsyncClient(timeout=httpx.Timeout(90.0, connect=15.0), follow_redirects=False)
    try:
        upstream = await client.send(
            client.build_request("GET", url, headers=upstream_headers),
            stream=True,
        )
        if upstream.status_code not in (200, 206):
            await upstream.aclose()
            await client.aclose()
            if 300 <= upstream.status_code < 400:
                raise HTTPException(status.HTTP_400_BAD_REQUEST, "The PDF host redirected the file request")
            raise HTTPException(status.HTTP_502_BAD_GATEWAY, f"PDF host returned HTTP {upstream.status_code}")

        content_type = upstream.headers.get("content-type", "").lower()
        if "pdf" not in content_type and not url.lower().split("?", 1)[0].endswith(".pdf"):
            await upstream.aclose()
            await client.aclose()
            raise HTTPException(status.HTTP_415_UNSUPPORTED_MEDIA_TYPE, "The requested file is not a PDF")

        declared_size = int(upstream.headers.get("content-length", "0") or 0)
        if declared_size > max_bytes:
            await upstream.aclose()
            await client.aclose()
            raise HTTPException(status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, "PDF exceeds the 100 MB limit")

        response_headers = {
            "Content-Disposition": "inline",
            "Accept-Ranges": upstream.headers.get("accept-ranges", "bytes"),
            "Cache-Control": "private, max-age=300",
        }
        for header in ("content-range", "content-length", "etag", "last-modified"):
            if header in upstream.headers:
                response_headers[header] = upstream.headers[header]

        async def stream_pdf():
            sent = 0
            try:
                async for chunk in upstream.aiter_raw():
                    sent += len(chunk)
                    if sent > max_bytes:
                        break
                    yield chunk
            finally:
                await upstream.aclose()
                await client.aclose()

        return StreamingResponse(
            stream_pdf(),
            status_code=upstream.status_code,
            media_type="application/pdf",
            headers=response_headers,
        )
    except HTTPException:
        raise
    except httpx.HTTPError:
        await client.aclose()
        raise HTTPException(status.HTTP_502_BAD_GATEWAY, "Could not retrieve the PDF")


@router.get("/{book_id}", response_model=BookOut)
def get_book(
    book_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    _user: CurrentUser,
):
    book = session.get(Book, book_id)
    if not book or book.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Book not found")

    cat_name = None
    if book.category_id:
        cat = session.get(Category, book.category_id)
        cat_name = cat.name if cat else None

    names = []
    for category_id in (book.category_ids or ([book.category_id] if book.category_id else [])):
        category = session.get(Category, category_id)
        if category:
            names.append(category.name)
    return _to_out(book, cat_name, names)


# ═══════════════════════════════════════════════════════════════
# POST /books — staff only
# ═══════════════════════════════════════════════════════════════
@router.post("", response_model=BookOut, status_code=status.HTTP_201_CREATED)
def create_book(
    body: BookIn,
    session: Annotated[Session, Depends(get_session)],
    user: StaffUser,
):
    selected_category_ids = list(dict.fromkeys(body.category_ids or ([body.category_id] if body.category_id else [])))
    categories = session.exec(select(Category).where(Category.id.in_(selected_category_ids))).all() if selected_category_ids else []
    if len(categories) != len(selected_category_ids):
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "One or more selected programmes were not found")
    cat_name = categories[0].name if categories else None

    # A book code identifies this catalogue title/edition within DII.
    # ISBN identifies the publisher's edition; it is not the library barcode.
    book_code = (body.book_code or "").strip().upper() or None
    if book_code:
        clash = session.exec(select(Book).where(Book.book_code == book_code)).first()
        if clash:
            raise HTTPException(status.HTTP_409_CONFLICT, "This library book code is already in use.")
    else:
        for _ in range(10):
            candidate = f"DII-{datetime.now(timezone.utc):%y}-{secrets.token_hex(3).upper()}"
            clash = session.exec(select(Book).where(Book.book_code == candidate)).first()
            if not clash:
                book_code = candidate
                break
        if not book_code:
            raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, "Could not generate a unique library book code. Please retry.")

    # Each physical copy gets its own unique barcode, even when titles share an ISBN.
    generated_copies = [
        {"id": f"{book_code}-{i:03d}", "status": "available"}
        for i in range(1, body.total_copies + 1)
    ]

    book_data = body.model_dump()
    # JSONB stores UUIDs as strings; keep the legacy FK as a UUID.
    book_data["category_ids"] = [str(category_id) for category_id in selected_category_ids]
    book_data["category_id"] = selected_category_ids[0] if selected_category_ids else None
    book_data["book_code"] = book_code
    book_data.pop("copy_ids", None) # prevent overriding

    book = Book(
        **book_data,
        available_copies=body.total_copies,
        added_by=user.id,
        copy_ids=generated_copies,
    )
    session.add(book)
    session.commit()
    session.refresh(book)

    names = []
    for category_id in (book.category_ids or ([book.category_id] if book.category_id else [])):
        category = session.get(Category, category_id)
        if category:
            names.append(category.name)
    return _to_out(book, cat_name, names)


# ═══════════════════════════════════════════════════════════════
# PATCH /books/{id} — staff only
# ═══════════════════════════════════════════════════════════════
@router.patch("/{book_id}", response_model=BookOut)
def update_book(
    book_id: uuid.UUID,
    body: BookUpdateIn,
    session: Annotated[Session, Depends(get_session)],
    _user: StaffUser,
):
    book = session.get(Book, book_id)
    if not book or book.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Book not found")

    data = body.model_dump(exclude_unset=True)
    if "category_ids" in data:
        selected = list(dict.fromkeys(data["category_ids"] or []))
        categories = session.exec(select(Category).where(Category.id.in_(selected))).all() if selected else []
        if len(categories) != len(selected):
            raise HTTPException(status.HTTP_400_BAD_REQUEST, "One or more selected programmes were not found")
        data["category_ids"] = [str(category_id) for category_id in selected]
        data["category_id"] = selected[0] if selected else None

    # book_code uniqueness if changed
    if "book_code" in data and data["book_code"] and data["book_code"] != book.book_code:
        clash = session.exec(
            select(Book).where(Book.book_code == data["book_code"])
        ).first()
        if clash:
            raise HTTPException(status.HTTP_409_CONFLICT, "book_code already used")

    # Library book codes are stable accession identifiers. Changing one after
    # labels have been printed would orphan existing physical-copy barcodes.
    if "book_code" in data and data["book_code"] and data["book_code"] != book.book_code:
        if book.copy_ids:
            raise HTTPException(
                status.HTTP_409_CONFLICT,
                "This book already has copy barcodes. Its library book code cannot be changed; create a new catalogue record instead.",
            )

    # Reconcile physical copy records instead of changing counts alone.
    if "total_copies" in data and data["total_copies"] is not None:
        new_total = data["total_copies"]
        copies = list(book.copy_ids or [])
        checked_out = [c for c in copies if c.get("status") != "available"]
        if new_total < len(checked_out):
            raise HTTPException(
                status.HTTP_409_CONFLICT,
                f"Cannot reduce to {new_total} copies: {len(checked_out)} copies are currently on loan or otherwise unavailable.",
            )
        if new_total < len(copies):
            remove_count = len(copies) - new_total
            for index in range(len(copies) - 1, -1, -1):
                if remove_count and copies[index].get("status") == "available":
                    copies.pop(index)
                    remove_count -= 1
        elif new_total > len(copies):
            prefix = book.book_code or f"DII-{str(book.id)[:8].upper()}"
            used = set()
            for copy in copies:
                suffix = str(copy.get("id", "")).rsplit("-", 1)[-1]
                if suffix.isdigit():
                    used.add(int(suffix))
            next_number = max(used, default=0) + 1
            while len(copies) < new_total:
                copies.append({"id": f"{prefix}-{next_number:03d}", "status": "available"})
                next_number += 1
        book.copy_ids = copies
        book.total_copies = new_total
        book.available_copies = sum(1 for c in copies if c.get("status") == "available")

    for k, v in data.items():
        if k != "total_copies":
            setattr(book, k, v)

    book.updated_at = datetime.now(timezone.utc)
    session.add(book)
    session.commit()
    session.refresh(book)

    cat_name = None
    if book.category_id:
        cat = session.get(Category, book.category_id)
        cat_name = cat.name if cat else None

    names = []
    for category_id in (book.category_ids or ([book.category_id] if book.category_id else [])):
        category = session.get(Category, category_id)
        if category:
            names.append(category.name)
    return _to_out(book, cat_name, names)


# ═══════════════════════════════════════════════════════════════
# DELETE /books/{id} — soft delete, admin only
# ═══════════════════════════════════════════════════════════════
@router.delete("/{book_id}")
def delete_book(
    book_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    _user: StaffUser,
):
    book = session.get(Book, book_id)
    if not book or book.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Book not found")

    book.deleted_at = datetime.now(timezone.utc)
    session.add(book)
    session.commit()
    return {"ok": True}

# ═══════════════════════════════════════════════════════════════
# GET /books/saved — user's saved books
# ═══════════════════════════════════════════════════════════════
@router.get("/saved/list", response_model=list[BookOut])
def list_saved(
    session: Annotated[Session, Depends(get_session)],
    user: CurrentUser,
):
    rows = session.exec(
        select(SavedBook).where(SavedBook.user_id == user.id)
        .order_by(SavedBook.created_at.desc())
    ).all()

    result = []
    for row in rows:
        book = session.get(Book, row.book_id)
        if not book or book.deleted_at is not None:
            continue
        cat_name = None
        if book.category_id:
            cat = session.get(Category, book.category_id)
            cat_name = cat.name if cat else None
        category_ids = book.category_ids or ([book.category_id] if book.category_id else [])
        category_names = []
        for category_id in category_ids:
            category = session.get(Category, category_id)
            if category:
                category_names.append(category.name)
        result.append(_to_out(book, cat_name, category_names))
    return result


# ═══════════════════════════════════════════════════════════════
# POST /books/{id}/save
# ═══════════════════════════════════════════════════════════════
@router.post("/{book_id}/save")
def save_book(
    book_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    user: CurrentUser,
):
    book = session.get(Book, book_id)
    if not book or book.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Book not found")

    existing = session.exec(
        select(SavedBook).where(
            SavedBook.user_id == user.id,
            SavedBook.book_id == book_id,
        )
    ).first()
    if existing:
        return {"ok": True, "saved": True}

    saved = SavedBook(user_id=user.id, book_id=book_id)
    session.add(saved)
    session.commit()
    return {"ok": True, "saved": True}


# ═══════════════════════════════════════════════════════════════
# DELETE /books/{id}/save
# ═══════════════════════════════════════════════════════════════
@router.delete("/{book_id}/save")
def unsave_book(
    book_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    user: CurrentUser,
):
    existing = session.exec(
        select(SavedBook).where(
            SavedBook.user_id == user.id,
            SavedBook.book_id == book_id,
        )
    ).first()
    if existing:
        session.delete(existing)
        session.commit()
    return {"ok": True, "saved": False}

# ═══════════════════════════════════════════════════════════════
# GET /books/proxy-pdf — Bypass CORS for external PDFs
# ═══════════════════════════════════════════════════════════════

# ═══════════════════════════════════════════════════════════════
@router.get("/by-copy/{copy_code}")
def get_book_by_copy(
    copy_code: str,
    session: Annotated[Session, Depends(get_session)],
    _user: CurrentUser,
):
    # Search in the JSONB copy_ids array
    from sqlmodel import text
    stmt = select(Book).where(
        text("copy_ids @> CAST(:copy_filter AS jsonb)")
    ).params(copy_filter=json.dumps([{"id": copy_code}]))
    book = session.exec(stmt).first()
    
    if not book:
        raise HTTPException(
            status.HTTP_404_NOT_FOUND, 
            f"Barcode '{copy_code}' is not registered in the library."
        )
        
    # Get category name
    cat_name = None
    if book.category_id:
        cat = session.get(Category, book.category_id)
        cat_name = cat.name if cat else None
        
    names = []
    for category_id in (book.category_ids or ([book.category_id] if book.category_id else [])):
        category = session.get(Category, category_id)
        if category:
            names.append(category.name)
    return _to_out(book, cat_name, names)

