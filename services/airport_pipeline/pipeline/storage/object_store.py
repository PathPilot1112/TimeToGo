import json
from pathlib import Path
from typing import Optional


class AirportObjectStore:
    """Versioned object storage abstraction supporting local disk and S3-compatible buckets."""

    def __init__(self, root_dir: Path, s3_bucket: Optional[str] = None) -> None:
        self.root_dir = root_dir
        self.s3_bucket = s3_bucket
        self.root_dir.mkdir(parents=True, exist_ok=True)

    def put_bytes(self, key: str, payload: bytes) -> str:
        target = self.root_dir / key
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(payload)

        if self.s3_bucket:
            import boto3

            boto3.client("s3").put_object(Bucket=self.s3_bucket, Key=key, Body=payload)
            return f"s3://{self.s3_bucket}/{key}"
        return str(target)

    def put_json(self, key: str, data: dict) -> str:
        return self.put_bytes(key, json.dumps(data, indent=2, sort_keys=True).encode("utf-8"))

    def get_bytes(self, key: str) -> Optional[bytes]:
        target = self.root_dir / key
        if target.exists():
            return target.read_bytes()
        return None

    def list_versions(self, icao: str) -> list[str]:
        airport_dir = self.root_dir / icao.upper()
        if not airport_dir.exists():
            return []
        return sorted([p.name for p in airport_dir.iterdir() if p.is_dir()])
