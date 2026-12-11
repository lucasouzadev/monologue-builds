"""Print fixed test IDs and verdicts only. Do not print or upload the raw Xcode log."""
from pathlib import Path
import re
import sys

names = (
    "testSearchKeyboardDismissal",
    "testDrawerAndTabOwnership",
    "testDedicatedCollectionsAndExactDay",
    "testLetterSearchReaderAndContacts",
    "testCustomColorApplyCancelAndRelaunch",
)
raw = Path(sys.argv[1]).read_text(encoding="utf-8", errors="replace")
failed = False
for name in names:
    results = re.findall(r"Test Case '[^'\n]*\b" + name + r"\]' (passed|failed)", raw)
    status = "PASS" if results and all(x == "passed" for x in results) else "FAIL" if results else "NOT RUN"
    print(f"QA_NAV {name}: {status}")
    failed |= status != "PASS"
sys.exit(1 if failed else 0)
