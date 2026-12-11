"""Read only version metadata of the unsigned compiled candidate."""
from pathlib import Path
import plistlib
import sys

app = Path(sys.argv[1])
fields = ("CFBundleVersion", "CFBundleShortVersionString")
def version(path):
    with (path / "Info.plist").open("rb") as f:
        info = plistlib.load(f)
    return tuple(str(info.get(field, "")) for field in fields)

parent = version(app)
extensions = list((app / "PlugIns").glob("*.appex"))
result = len(extensions) >= 2 and all(parent)
print(f"QA_NAV extensions present: {len(extensions)}")
for extension in extensions:
    matches = version(extension) == parent
    print(f"QA_NAV extension version equality: {'PASS' if matches else 'FAIL'}")
    result = result and matches
print(f"QA_NAV unsigned bundle versions: {'PASS' if result else 'FAIL'}")
sys.exit(0 if result else 1)
