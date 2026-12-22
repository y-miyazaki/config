"""Shared test helpers (`from helpers import ROOT, load_module, run_script`): repository root, script runner, module loading."""

from __future__ import annotations

import importlib.util
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def load_module(rel_path: str):
    """Import the script at ROOT/rel_path as a module; its directory is put on sys.path for sibling imports."""
    path = ROOT / rel_path
    if str(path.parent) not in sys.path:
        sys.path.insert(0, str(path.parent))
    spec = importlib.util.spec_from_file_location(path.stem, path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[path.stem] = module
    spec.loader.exec_module(module)
    return module


def run_script(
    rel_path: str, *args: str, cwd: Path | None = None, env: dict[str, str] | None = None, input_text: str | None = None
) -> subprocess.CompletedProcess:
    """Run the Python script at ROOT/rel_path with args; env entries override a copy of os.environ."""
    full_env = {**os.environ, **(env or {})}
    return subprocess.run(
        [sys.executable, str(ROOT / rel_path), *args],
        capture_output=True,
        text=True,
        check=False,
        cwd=cwd,
        env=full_env,
        input=input_text,
    )
