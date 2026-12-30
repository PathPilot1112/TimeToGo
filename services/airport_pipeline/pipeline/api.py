from pathlib import Path
from typing import Optional

from fastapi import FastAPI, HTTPException, Response
from pydantic import BaseModel

from .runner import build_airport_package
from .storage.object_store import AirportObjectStore

STORE_DIR = Path(__file__).resolve().parent.parent / "data_packages"
store = AirportObjectStore(STORE_DIR)

app = FastAPI(
    title="TimeToGo Airport Geometry API",
    version="1.0.0",
    description="Versioned Multi-LOD glTF/GLB Airport Geometry & Provenance Metadata API",
)


class BuildRequest(BaseModel):
    version: Optional[str] = None
    tiles3d_provider: Optional[str] = None
    tiles3d_url: Optional[str] = None


@app.get("/healthz")
def healthz() -> dict:
    return {"status": "ok", "service": "airport-geometry-pipeline"}


@app.get("/v1/airports/{icao}/packages")
def list_airport_packages(icao: str) -> dict:
    code = icao.strip().upper()
    return {"icao": code, "versions": store.list_versions(code)}


@app.get("/v1/airports/{icao}/packages/{version}/manifest")
def get_package_manifest(icao: str, version: str) -> Response:
    code = icao.strip().upper()
    key = f"{code}/latest.json" if version == "latest" else f"{code}/{version}/manifest.json"
    data = store.get_bytes(key)
    if not data:
        raise HTTPException(status_code=404, detail="Airport package manifest not found.")
    return Response(content=data, media_type="application/json")


@app.get("/v1/airports/{icao}/packages/{version}/artifacts/{artifact_name}")
def download_artifact(icao: str, version: str, artifact_name: str) -> Response:
    code = icao.strip().upper()
    if "/" in artifact_name or ".." in artifact_name:
        raise HTTPException(status_code=400, detail="Invalid artifact name.")
    data = store.get_bytes(f"{code}/{version}/{artifact_name}")
    if not data:
        raise HTTPException(status_code=404, detail="Artifact not found.")
    media = "model/gltf-binary" if artifact_name.endswith(".glb") else "application/json"
    return Response(content=data, media_type=media)


@app.post("/v1/airports/{icao}/build")
def trigger_build(icao: str, body: BuildRequest) -> dict:
    try:
        return build_airport_package(
            icao=icao,
            store=store,
            version=body.version,
            tiles3d_provider=body.tiles3d_provider,
            tiles3d_url=body.tiles3d_url,
        )
    except LookupError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc
