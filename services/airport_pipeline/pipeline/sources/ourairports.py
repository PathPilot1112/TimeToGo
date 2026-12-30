import csv
import io
from pathlib import Path
from typing import Optional

from ..models import AirportReference, SourceProvenance


def parse_ourairports_csv(
    csv_text: str,
    target_icao: str,
) -> Optional[AirportReference]:
    code = target_icao.strip().upper()
    reader = csv.DictReader(io.StringIO(csv_text))
    for row in reader:
        ident = (row.get("ident") or "").strip().upper()
        gps_code = (row.get("gps_code") or "").strip().upper()
        if ident != code and gps_code != code:
            continue
        lat = float(row["latitude_deg"])
        lon = float(row["longitude_deg"])
        elev_ft_raw = (row.get("elevation_ft") or "").strip()
        elev_m = float(elev_ft_raw) * 0.3048 if elev_ft_raw else 0.0
        iata = (row.get("iata_code") or "").strip().upper() or None
        return AirportReference(
            icao=code,
            iata=iata,
            name=(row.get("name") or code).strip(),
            latitude_deg=lat,
            longitude_deg=lon,
            elevation_m=elev_m,
            country_code=(row.get("iso_country") or "").strip().upper(),
            source=SourceProvenance(
                source="ourairports",
                source_id=str(row.get("id") or code),
                license_name="Public Domain (CC0)",
                attribution="OurAirports (David Megginson)",
            ),
        )
    return None


def load_airport_reference(
    target_icao: str,
    local_csv_path: Optional[Path] = None,
) -> AirportReference:
    if local_csv_path and local_csv_path.exists():
        text = local_csv_path.read_text(encoding="utf-8")
        ref = parse_ourairports_csv(text, target_icao)
        if ref:
            return ref

    import httpx

    resp = httpx.get(
        "https://davidmegginson.github.io/ourairports-data/airports.csv",
        timeout=20.0,
        headers={"User-Agent": "TimeToGo-AirportPipeline/1.0"},
    )
    resp.raise_for_status()
    ref = parse_ourairports_csv(resp.text, target_icao)
    if not ref:
        raise LookupError(f"Airport ICAO '{target_icao}' not found in OurAirports dataset.")
    return ref
