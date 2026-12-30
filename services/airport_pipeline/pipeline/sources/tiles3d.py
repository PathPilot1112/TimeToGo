from typing import Optional
from ..models import Tiles3DReference


def build_tiles3d_context(provider: Optional[str], tileset_url: Optional[str]) -> Optional[Tiles3DReference]:
    """Licensed 3D Tiles (e.g., Google / Cesium) forbid rebaking into third-party storage.
    This descriptor strictly attaches runtime streaming metadata where permitted.
    """
    if not provider or not tileset_url:
        return None
    return Tiles3DReference(
        provider=provider.strip(),
        tileset_url=tileset_url.strip(),
        license_note="Runtime-streamed only under upstream 3D Tiles license; not cached or redistributed in GLB packages.",
        streaming_only=True,
    )
