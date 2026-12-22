"""Shared pytest fixtures; the helper functions live in helpers.py (on the pythonpath)."""

from __future__ import annotations

from pathlib import Path

import pytest
from helpers import ROOT


@pytest.fixture
def root() -> Path:
    return ROOT
