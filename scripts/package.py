"""Build only the distributable addon, never the game client's saved data."""
from pathlib import Path, PurePosixPath
import hashlib
import re
import zipfile

root = Path(__file__).resolve().parent.parent
addon = root / "PartyLedger"
toc = addon / "PartyLedger.toc"
text = toc.read_text(encoding="utf-8-sig")
match = re.search(r"^## Version:\s*(\d+\.\d+\.\d+)\s*$", text, re.M)
if not match:
    raise SystemExit("Expected a numeric X.Y.Z version in PartyLedger.toc")
version = match.group(1)
codec = (addon / "Codec.lua").read_text(encoding="utf-8")
if not re.search(r'^PL\.VERSION\s*=\s*"' + re.escape(version) + r'"\s*$', codec, re.M):
    raise SystemExit("TOC and Codec.lua versions disagree")

# Package only explicit TOC entries and addon media. Reject traversal,
# unexpected directory paths and links outside the checkout.
files = {toc, addon / "README.txt"}
for line in text.splitlines():
    line = line.strip()
    if not line or line.startswith("#"):
        continue
    rel = PurePosixPath(line.replace("\\", "/"))
    if rel.is_absolute() or ".." in rel.parts or rel.suffix.lower() not in {".lua", ".xml"} or any(x.startswith(".") for x in rel.parts):
        raise SystemExit(f"Unexpected TOC file: {line}")
    files.add(addon.joinpath(*rel.parts))
media = addon / "Media"
if media.exists():
    for path in media.rglob("*"):
        if path.is_symlink():
            raise SystemExit(f"Symlink not permitted: {path}")
        if path.is_file() and path.suffix.lower() in {".tga", ".blp", ".png", ".jpg", ".jpeg", ".ogg", ".wav", ".ttf"}:
            files.add(path)
out = root / "dist"
out.mkdir(exist_ok=True)
archive = out / f"PartyAtlas-v{version}-forever.zip"
for path in files:
    if not path.is_file() or path.is_symlink() or not path.resolve().is_relative_to(addon.resolve()):
        raise SystemExit(f"Missing or unsafe addon file: {path}")
with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for path in sorted(files):
        z.write(path, path.relative_to(root).as_posix())
with zipfile.ZipFile(archive) as z:
    if z.testzip() is not None or "PartyLedger/PartyLedger.toc" not in z.namelist():
        raise SystemExit("Invalid ZIP")
    assert all(n.startswith("PartyLedger/") for n in z.namelist())
print(f"Built {archive.relative_to(root)}")
print(f"sha256 {hashlib.sha256(archive.read_bytes()).hexdigest()}")
