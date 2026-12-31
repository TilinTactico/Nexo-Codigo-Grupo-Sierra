"""Portal de trazabilidad — Grupo Sierra Verde (NEXO como Código).

Lotes y eventos de trazabilidad con PostgreSQL, login SSO (OIDC) contra Keycloak
y una consulta pública de solo lectura.
"""
import html
import os
from contextlib import asynccontextmanager
from urllib.parse import urlencode

import psycopg
from authlib.integrations.starlette_client import OAuth
from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool
from pydantic import BaseModel, Field
from starlette.middleware.sessions import SessionMiddleware

DSN = os.environ["DATABASE_URL"]
PUBLIC_URL = os.environ["PUBLIC_URL"].rstrip("/")
ISSUER = os.environ["OIDC_ISSUER"]

pool = ConnectionPool(
    DSN, min_size=1, max_size=10, open=False, kwargs={"row_factory": dict_row}
)

SCHEMA = """
CREATE TABLE IF NOT EXISTS lotes (
    id SERIAL PRIMARY KEY,
    codigo TEXT UNIQUE NOT NULL,
    producto TEXT NOT NULL,
    origen TEXT NOT NULL,
    creado_por TEXT,
    creado_en TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS eventos (
    id SERIAL PRIMARY KEY,
    lote_id INTEGER NOT NULL REFERENCES lotes(id) ON DELETE CASCADE,
    tipo TEXT NOT NULL,
    ubicacion TEXT NOT NULL,
    nota TEXT NOT NULL DEFAULT '',
    creado_por TEXT,
    creado_en TIMESTAMPTZ NOT NULL DEFAULT now()
);
"""

SEED = [
    "INSERT INTO lotes (codigo, producto, origen, creado_por) "
    "VALUES ('DEMO-001', 'Aguacate Hass', 'Xalapa', 'sistema') ON CONFLICT (codigo) DO NOTHING",
    "INSERT INTO eventos (lote_id, tipo, ubicacion, nota, creado_por) "
    "SELECT id, 'cosecha', 'Huerta Xalapa', 'Cosecha del lote', 'sistema' FROM lotes "
    "WHERE codigo = 'DEMO-001' AND NOT EXISTS "
    "(SELECT 1 FROM eventos WHERE lote_id = lotes.id)",
    "INSERT INTO eventos (lote_id, tipo, ubicacion, nota, creado_por) "
    "SELECT id, 'empaque', 'Planta Coatepec', 'Empaque y etiquetado', 'sistema' FROM lotes "
    "WHERE codigo = 'DEMO-001' AND (SELECT count(*) FROM eventos WHERE lote_id = lotes.id) = 1",
]


@asynccontextmanager
async def lifespan(_: FastAPI):
    pool.open(wait=True, timeout=60)
    with pool.connection() as conn:
        conn.execute(SCHEMA)
        for stmt in SEED:
            conn.execute(stmt)
    yield
    pool.close()


app = FastAPI(title="Portal de trazabilidad — Sierra Verde", lifespan=lifespan)
app.add_middleware(
    SessionMiddleware,
    secret_key=os.environ["SESSION_SECRET"],
    same_site="lax",
    https_only=True,
    max_age=3600,
)

oauth = OAuth()
oauth.register(
    name="keycloak",
    server_metadata_url=f"{ISSUER}/.well-known/openid-configuration",
    client_id=os.environ["OIDC_CLIENT_ID"],
    client_secret=os.environ["OIDC_CLIENT_SECRET"],
    client_kwargs={"scope": "openid profile email"},
)


def require_user(request: Request) -> dict:
    user = request.session.get("user")
    if not user:
        raise HTTPException(status_code=401, detail="Inicia sesión en /login")
    return user


class LoteIn(BaseModel):
    codigo: str = Field(min_length=1, max_length=40)
    producto: str = Field(min_length=1, max_length=80)
    origen: str = Field(min_length=1, max_length=80)


class EventoIn(BaseModel):
    tipo: str = Field(min_length=1, max_length=40)
    ubicacion: str = Field(min_length=1, max_length=80)
    nota: str = Field(default="", max_length=300)


def _lote_con_eventos(codigo: str) -> dict:
    with pool.connection() as conn:
        lote = conn.execute(
            "SELECT id, codigo, producto, origen, creado_en FROM lotes WHERE codigo = %s",
            (codigo,),
        ).fetchone()
        if not lote:
            raise HTTPException(status_code=404, detail="Lote no encontrado")
        eventos = conn.execute(
            "SELECT tipo, ubicacion, nota, creado_en FROM eventos "
            "WHERE lote_id = %s ORDER BY creado_en, id",
            (lote["id"],),
        ).fetchall()
    lote.pop("id")
    return {"lote": lote, "eventos": eventos}


@app.get("/healthz")
def healthz():
    with pool.connection() as conn:
        conn.execute("SELECT 1")
    return {"status": "ok"}


@app.get("/publico/lotes/{codigo}")
def consulta_publica(codigo: str):
    """Consulta pública de solo lectura de la trazabilidad de un lote."""
    return _lote_con_eventos(codigo)


ESTILO = """
*{box-sizing:border-box}
body{margin:0;font-family:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;background:#eef3ec;color:#1f2d1f}
header{background:#1f5c33;color:#fff;padding:14px 24px;display:flex;flex-wrap:wrap;gap:12px;justify-content:space-between;align-items:center}
header strong{font-size:1.1rem}
header div{display:flex;gap:14px;align-items:center}
main{max-width:760px;margin:40px auto;padding:0 16px}
.panel{background:#fff;border-radius:14px;padding:32px;box-shadow:0 6px 24px rgba(31,92,51,.12)}
h1{margin:0 0 8px;color:#1f5c33;font-size:1.7rem}
.tarjetas{display:grid;gap:16px;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));margin-top:24px}
.tarjeta{display:block;border:1px solid #cfdecb;border-radius:10px;padding:18px;text-decoration:none;color:inherit}
.tarjeta:hover,.tarjeta:focus{border-color:#1f5c33;background:#f4f9f2}
.tarjeta b{display:block;color:#1f5c33;margin-bottom:6px}
.boton{background:#fff;color:#1f5c33;border-radius:8px;padding:8px 16px;font-weight:600;text-decoration:none}
"""


def _tarjeta(url: str, titulo: str, texto: str) -> str:
    return f'<a class="tarjeta" href="{url}"><b>{titulo}</b>{texto}</a>'


@app.get("/", response_class=HTMLResponse)
def inicio(request: Request):
    user = request.session.get("user")
    tarjetas = _tarjeta(
        "/publico/lotes/DEMO-001", "Consulta pública", "Trazabilidad del lote DEMO-001"
    )
    if user:
        nombre = html.escape(user.get("nombre") or user.get("usuario") or "usuario")
        acceso = f'<span>Sesión de <b>{nombre}</b></span><a class="boton" href="/logout">Salir</a>'
        tarjetas += _tarjeta("/api/lotes", "Lotes registrados", "Listado completo de la API")
    else:
        acceso = '<a class="boton" href="/login">Iniciar sesión con SSO (Keycloak)</a>'
    tarjetas += _tarjeta("/docs", "Documentación", "Explorar y probar la API")
    return (
        '<!doctype html><html lang="es"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width, initial-scale=1">'
        f"<title>Trazabilidad — Grupo Sierra Verde</title><style>{ESTILO}</style></head><body>"
        f"<header><strong>Grupo Sierra Verde</strong><div>{acceso}</div></header>"
        '<main><section class="panel"><h1>Portal de trazabilidad</h1>'
        "<p>Seguimiento de cada lote, desde la cosecha hasta el empaque.</p>"
        f'<div class="tarjetas">{tarjetas}</div></section></main></body></html>'
    )


@app.get("/login")
async def login(request: Request):
    return await oauth.keycloak.authorize_redirect(request, f"{PUBLIC_URL}/callback")


@app.get("/callback")
async def callback(request: Request):
    token = await oauth.keycloak.authorize_access_token(request)
    info = token.get("userinfo") or {}
    request.session["user"] = {
        "usuario": info.get("preferred_username"),
        "nombre": info.get("name"),
        "email": info.get("email"),
    }
    # Keycloak lo pide al cerrar sesión para no mostrar una confirmación
    request.session["id_token"] = token.get("id_token")
    return RedirectResponse("/")


@app.get("/logout")
async def logout(request: Request):
    id_token = request.session.get("id_token")
    request.session.clear()
    # Cerrar también la sesión SSO; si no, /login vuelve a entrar sin pedir contraseña
    metadata = await oauth.keycloak.load_server_metadata()
    params = {
        "client_id": os.environ["OIDC_CLIENT_ID"],
        "post_logout_redirect_uri": f"{PUBLIC_URL}/",
    }
    if id_token:
        params["id_token_hint"] = id_token
    return RedirectResponse(f"{metadata['end_session_endpoint']}?{urlencode(params)}")


@app.get("/api/lotes")
def listar_lotes(_: dict = Depends(require_user)):
    with pool.connection() as conn:
        return conn.execute(
            "SELECT codigo, producto, origen, creado_por, creado_en FROM lotes ORDER BY creado_en DESC"
        ).fetchall()


@app.post("/api/lotes", status_code=201)
def crear_lote(datos: LoteIn, user: dict = Depends(require_user)):
    try:
        with pool.connection() as conn:
            conn.execute(
                "INSERT INTO lotes (codigo, producto, origen, creado_por) VALUES (%s, %s, %s, %s)",
                (datos.codigo, datos.producto, datos.origen, user.get("usuario")),
            )
    except psycopg.errors.UniqueViolation:
        raise HTTPException(status_code=409, detail="El código de lote ya existe")
    return {"codigo": datos.codigo}


@app.post("/api/lotes/{codigo}/eventos", status_code=201)
def agregar_evento(codigo: str, datos: EventoIn, user: dict = Depends(require_user)):
    with pool.connection() as conn:
        lote = conn.execute("SELECT id FROM lotes WHERE codigo = %s", (codigo,)).fetchone()
        if not lote:
            raise HTTPException(status_code=404, detail="Lote no encontrado")
        conn.execute(
            "INSERT INTO eventos (lote_id, tipo, ubicacion, nota, creado_por) VALUES (%s, %s, %s, %s, %s)",
            (lote["id"], datos.tipo, datos.ubicacion, datos.nota, user.get("usuario")),
        )
    return {"codigo": codigo, "tipo": datos.tipo}


@app.get("/api/lotes/{codigo}")
def detalle_lote(codigo: str, _: dict = Depends(require_user)):
    return _lote_con_eventos(codigo)
