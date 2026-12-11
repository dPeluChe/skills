"""Constants and path helpers shared by the screen-map extractor and graph checks."""
import os
import re

SKIP = {"node_modules", ".git", "dist", "build", "out", ".next", "coverage", ".turbo",
        "storybook-static", "docs", "public", "vendor", ".venv", "venv", "__pycache__"}
DESTR = re.compile(r"\b(delete|remove|destroy|eliminar|borrar)\b", re.I)
# Continue advances a wizard step by state, so it has no URL to follow (humanize registers.md)
NAV = re.compile(r"^(open|view|go|see|ver|abrir)$", re.I)


def skip_dir(name):
    return name in SKIP or name.startswith(".")


def rel(root, path):
    return os.path.relpath(path, root).replace(os.sep, "/")
