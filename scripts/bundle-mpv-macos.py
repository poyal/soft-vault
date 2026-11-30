"""Wrap IINA's signed libmpv and its non-system dependencies for media_kit."""
import os
import plistlib
import shutil
import subprocess
import sys
from pathlib import Path

source, framework = map(Path, sys.argv[1:])
version = framework / "Versions" / "A"
libraries = version / "Frameworks"
resources = version / "Resources"
libraries.mkdir(parents=True)
resources.mkdir()
pending = ["libmpv.2.dylib"]
copied = set()
while pending:
    name = pending.pop()
    if name in copied:
        continue
    copied.add(name)
    binary = source / name
    target = version / "Mpv" if name == "libmpv.2.dylib" else libraries / name
    shutil.copy2(binary, target)
    # Preserve both slices and include the union of their dependencies.
    for arch in ("arm64", "x86_64"):
        lines = subprocess.check_output(["otool", "-arch", arch, "-L", binary], text=True)
        for line in lines.splitlines()[1:]:
            dep = line.strip().split(" (compatibility version")[0]
            if dep.startswith(("/usr/lib/", "/System/Library/")):
                continue
            if not dep.startswith("@rpath/") or "/" in dep[7:]:
                raise ValueError(f"Unexpected dependency of {name}: {dep}")
            pending.append(dep[7:])

engine = version / "Mpv"
os.chmod(engine, 0o755)
subprocess.run(["install_name_tool", "-id", "@rpath/Mpv.framework/Versions/A/Mpv",
                "-add_rpath", "@loader_path/Frameworks", engine], check=True)
for name in ("Mpv", "Resources", "Frameworks"):
    (framework / name).symlink_to("Versions/Current/" + name)
(framework / "Versions" / "Current").symlink_to("A")
with (resources / "Info.plist").open("wb") as info:
    plistlib.dump(dict(CFBundleExecutable="Mpv", CFBundleIdentifier="app.softvault.libmpv",
                       CFBundleName="Mpv", CFBundlePackageType="FMWK", CFBundleVersion="1",
                       CFBundleShortVersionString="0.41.0", LSMinimumSystemVersion="12.0"), info)
subprocess.run(["codesign", "--force", "--sign", "-", framework], check=True)
subprocess.run(["codesign", "--verify", "--deep", "--strict", framework], check=True)
