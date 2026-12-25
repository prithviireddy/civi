import ssl
from sqlalchemy import inspect, text
from sqlalchemy.ext.asyncio import AsyncSession, create_async_engine
from sqlalchemy.orm import sessionmaker, DeclarativeBase
from config import settings

# Strip any ?ssl=... query param from the URL and handle SSL via connect_args instead.
# This avoids asyncpg receiving unknown keyword arguments like 'sslmode' or 'channel_binding'.
db_url = settings.DATABASE_URL.split("?")[0]

# SQLite (local testing) has no SSL option.
connect_args = {} if db_url.startswith("sqlite") else {"ssl": ssl.create_default_context()}

engine = create_async_engine(db_url, echo=False, connect_args=connect_args)

AsyncSessionLocal = sessionmaker(
    bind=engine,
    class_=AsyncSession,
    expire_on_commit=False,
)


class Base(DeclarativeBase):
    pass


def add_missing_columns(conn) -> None:
    """Bring an existing database up to date.

    create_all() makes new tables but never changes existing ones. Every column
    added after the first release is nullable, so older rows and older versions
    of the app keep working.
    """
    inspector = inspect(conn)
    guard = "IF NOT EXISTS " if conn.dialect.name == "postgresql" else ""
    for table in Base.metadata.sorted_tables:
        existing = {c["name"] for c in inspector.get_columns(table.name)}
        for column in table.columns:
            if column.name not in existing:
                assert column.nullable, f"{table.name}.{column.name} must be nullable"
                kind = column.type.compile(conn.dialect)
                conn.execute(text(f"ALTER TABLE {table.name} ADD COLUMN {guard}{column.name} {kind}"))


async def get_db():
    async with AsyncSessionLocal() as session:
        try:
            yield session
        finally:
            await session.close()