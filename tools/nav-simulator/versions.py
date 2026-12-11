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
expected = {"ExpoWidgetsTarget.appex": "widgets", "expo-sharing-extension.appex": "share"}
present = {extension.name for extension in extensions}
result = all(name in present for name in expected) and all(parent)
for name, kind in expected.items():
    if name not in present:
        print(f"QA_NAV {kind}: NOT RUN (extension missing)")
print(f"QA_NAV extensions present: {len(extensions)}")
for extension in extensions:
    matches = version(extension) == parent
    kind = expected.get(extension.name, "other")
    print(f"QA_NAV {kind} extension version equality: {'PASS' if matches else 'FAIL'}")
    result = result and matches
print(f"QA_NAV unsigned bundle versions: {'PASS' if result else 'FAIL'}")
sys.exit(0 if result else 1)
