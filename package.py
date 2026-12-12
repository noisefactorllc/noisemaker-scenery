"""Build an importable ZIP for each scene using the Python standard library."""

import json
from io import BytesIO
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parent


def pack(scene):
    definition = json.loads((scene / "definition.json").read_bytes())
    programs = {step["program"] for step in definition["passes"]}
    files = ["definition.json", "LICENSE"]
    for program in sorted(programs):
        if not program.isidentifier():
            raise ValueError(f"{scene.name}: invalid shader name {program!r}")
        files.extend(f"{lang}/{program}.{lang}" for lang in ("glsl", "wgsl"))

    # Include each shared pass once and keep timestamps independent of checkout time.
    data = BytesIO()
    with ZipFile(data, "w") as archive:
        for name in files:
            entry = ZipInfo(name)
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, (scene / name).read_bytes(), compress_type=ZIP_DEFLATED)
    return data.getvalue()


if __name__ == "__main__":
    output = ROOT / "dist"
    output.mkdir(exist_ok=True)
    for directory in sorted((ROOT / "effects").iterdir()):
        if directory.is_dir():
            path = output / f"{directory.name}.zip"
            path.write_bytes(pack(directory))
            print(path.relative_to(ROOT))
