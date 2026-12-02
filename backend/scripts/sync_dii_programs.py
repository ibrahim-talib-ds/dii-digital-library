#!/usr/bin/env python3
"""Synchronize the official DII programme list without deleting book categories or books."""
from datetime import datetime, timezone
from sqlmodel import Session, select
from app.database import engine
from app.models import Category

PROGRAMS = [
    ("artificial-intelligence", "Artificial Intelligence", "Machine learning, deep learning and intelligent systems — from theory to deployed products.", 4, "Available upon request"),
    ("cybersecurity", "Cybersecurity", "Protect systems, networks and data: ethical hacking, cryptography, digital forensics and security operations.", 4, "Available upon request"),
    ("digital-economy", "Digital Economy", "How digital platforms, fintech and data reshape markets — economics for the digital age.", 4, "Available upon request"),
    ("analytical-economics", "Analytical Economics", "Quantitative economics, econometrics and data science for evidence-based decisions.", 4, "Available upon request"),
    ("business-administration", "Business Administration", "Management, entrepreneurship and innovation — developing leaders who can lead organisations and build startups.", 4, "Available upon request"),
    ("computer-science", "Computer Science", "Algorithms, software engineering, systems and networks — the foundations of modern technology.", 4, "25 000 TJS"),
    ("mathematics-computer-science", "Mathematics & Computer Science", "Rigorous mathematics meets computing: modelling, optimisation, cryptography and theory.", 4, "Available upon request"),
    ("physics-computer-science", "Physics & Computer Science", "Physics and computation together: simulation, scientific computing and data from the physical world.", 4, "23 000 TJS"),
    ("biotechnology", "Biotechnology", "Molecular biology, genetics and bioinformatics for health, agriculture and the environment.", 4, "23 000 TJS"),
    ("chemistry-biology", "Chemistry & Biology", "The chemistry of life: laboratory science, biochemistry and analytical methods.", 4, "Available upon request"),
    ("computer-science-msc", "Computer Science (MSc)", "Advanced computer science: AI, distributed systems and research — for engineers ready to lead.", 2, "Available upon request"),
]

with Session(engine) as session:
    # Keep all former book categories intact, but hide them from the programme list.
    # Their books and category foreign keys are deliberately not modified.
    program_slugs = {p[0] for p in PROGRAMS}
    for category in session.exec(select(Category)).all():
        if category.slug not in program_slugs and category.is_active:
            category.is_active = False
            category.updated_at = datetime.now(timezone.utc)
            session.add(category)

    for order, (slug, name, description, years, tuition) in enumerate(PROGRAMS, start=1):
        full_description = f"{description}\n\nDegree: {'Master’s' if years == 2 else 'Bachelor’s'}\nDuration: {years} years\nTuition: {tuition}"
        category = session.exec(select(Category).where(Category.slug == slug)).first()
        if category is None:
            category = Category(
                slug=slug, name=name, description=full_description,
                icon="graduation-cap", color="#10234F", sort_order=order,
                is_active=True,
            )
        else:
            category.name = name
            category.description = full_description
            category.icon = "graduation-cap"
            category.color = "#10234F"
            category.sort_order = order
            category.is_active = True
            category.updated_at = datetime.now(timezone.utc)
        session.add(category)
    session.commit()

    active = session.exec(select(Category).where(Category.is_active == True).order_by(Category.sort_order)).all()
    print(f"Active DII programmes: {len(active)}")
    for item in active:
        print(f"{item.sort_order:02d}. {item.name} | {item.slug}")
    print("Legacy categories retained (inactive); no books were deleted or reassigned.")
