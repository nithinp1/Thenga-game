"""Write offline source links and license notices for the Windows extension."""
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
manifest = ROOT / "native/crew_link/Cargo.toml"
metadata = json.loads(subprocess.check_output([
    "cargo", "metadata", "--locked", "--offline", "--format-version", "1",
    "--manifest-path", str(manifest), "--filter-platform", "x86_64-pc-windows-msvc",
]))
packages = [x for x in metadata["packages"] if x["source"]]
texts = {}
directory = {}
for item in packages:
    root = Path(item["manifest_path"]).parent
    grants = []
    for path in sorted(root.iterdir()):
        if not path.is_file() or not path.name.lower().startswith(
            ("license", "licence", "copyright", "notice", "unlicense", "copying")
        ):
            continue
        content = path.read_text(encoding="utf-8-sig", errors="replace").strip()
        if not content:
            continue
        if content not in texts:
            texts[content] = len(texts) + 1
        grants.append(texts[content])
    directory[(item["name"],item["version"])] = grants

out = [
    "THENGA   /   Windows online extension   /   Third-party notices",
    "",
    "These packages come from crates.io. The table includes build dependencies.",
    "The exact, unmodified library source for each entry is linked below.",
    "For dual-licensed dependencies the package offers the choices shown.",
    "Apache 2.0 and MPL 2.0 are also supplied here in Iroh-Apache-2.0.txt",
    "and gdext-MPL-2.0.txt. Iroh, iroh-base, iroh-dns and related n0 crates",
    "are from the n0-computer project. See https://github.com/n0-computer/iroh.",
    "The godot-rust bindings are covered by MPL 2.0. Their source archives",
    "can be obtained from the matching links in this index. The THENGA",
    "extension source is in native/crew_link in the game source download.",
    "Repeated texts are printed once, identified by their reference number.",
    "",
]
for item in packages:
    name, version = item["name"], item["version"]
    grants = directory[(name, version)]
    if name=="nanoserde-derive":
        grants = next(refs for (other, _),refs in directory.items() if other=="nanoserde")
    out += [f"{name} {version}  |  {item['license'] or 'See license text'}",
            f"https://crates.io/api/v1/crates/{name}/{version}/download"]
    notes = [f"[{n}]" for n in grants]
    if "Apache-2.0" in (item["license"] or ""): notes.append("Iroh-Apache-2.0.txt")
    if item["license"]=="MPL-2.0": notes.append("gdext-MPL-2.0.txt")
    out += [" ".join(notes), ""]
for content, number in texts.items():
    out += ["="*70, f"[{number}]", content, ""]
(ROOT/"credits/Online-notices.txt").write_text("\n".join(out),encoding="utf-8")
print(f"Bundled notices from {len(packages)} packages and {len(texts)} distinct texts.")
