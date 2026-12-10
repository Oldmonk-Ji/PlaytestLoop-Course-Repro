"""Configuration for the optional, separately authorized production entry."""
from dataclasses import dataclass
from pathlib import Path, PurePosixPath
import json
import os
import re


@dataclass(frozen=True)
class Settings:
    run_root: Path
    previous_run: Path
    stage_root: Path
    short_code: Path
    route_code: Path
    seeta_remote_root: str
    infini_host: str
    infini_remote_root: str
    infini_runtime: str
    infini_existing_tools: str
    infini_first_cpu: int


def load(path):
    data = json.loads(Path(path).read_bytes())
    required = set(Settings.__dataclass_fields__)
    if set(data) != required:
        raise ValueError(f"configuration fields differ from template: {sorted(set(data) ^ required)}")
    for key in ("run_root", "previous_run", "stage_root", "short_code", "route_code"):
        real = Path(data[key])
        if not real.is_absolute():
            raise ValueError(f"{key} must be an absolute local path")
        data[key] = real.resolve()
    for key in ("seeta_remote_root", "infini_remote_root", "infini_runtime", "infini_existing_tools"):
        path = PurePosixPath(data[key])
        if not path.is_absolute() or ".." in path.parts or len(path.parts) < 3:
            raise ValueError(f"{key} must be a dedicated absolute remote path")
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]+", data["infini_host"]):
        raise ValueError("use a previously verified SSH host alias")
    if type(data["infini_first_cpu"]) is not int or data["infini_first_cpu"] < 0:
        raise ValueError("an authorized CPU base index is required")
    if data["run_root"] == data["previous_run"] or data["infini_remote_root"] == data["infini_runtime"]:
        raise ValueError("production requires fresh, separate output roots")
    if os.name == "nt" and data["run_root"].drive != data["stage_root"].drive:
        raise ValueError("Builder staging and run output must use the same Windows drive")
    return Settings(**data)


def active():
    path = os.environ.get("RSI100_PRODUCTION_CONFIG")
    if not path:
        raise RuntimeError("Use the offline verifier, or set RSI100_PRODUCTION_CONFIG for authorized live runs")
    return load(path)


SETTINGS = active()
