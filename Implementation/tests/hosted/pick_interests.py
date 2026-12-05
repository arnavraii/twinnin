#!/usr/bin/env python3
"""pick_interests.py — choose three interests on the device, and prove each one.

    python -I tests/hosted/pick_interests.py [count]

WHY THIS IS NOT THREE TAPS IN A ROW. The picker holds 84 tags in eight
categories and it scrolls, and the grid RE-LAYS OUT as chips are selected, so a
list of targets gathered once is stale by the second tap. Two runs chose three
tags from one dump, tapped them, and saved nothing — and because the counter
sits at the top of a list that had scrolled, the screen could not contradict it
either.

So each pick is independent: dump, choose something that is on screen now, tap
it, and **read the counter back** before going on. A tap that does not move the
counter is retried on a different tag rather than assumed.

The tag labels come from the database, because the screen renders a category's
display name while the column holds its key — matching on "not a category"
tapped three headings and reported a broken counter.

DEV only. Prints the labels it chose; nothing else.
"""

import json
import re
import subprocess
import sys

sys.path.insert(0, "tests/hosted")
import device_ui  # noqa: E402

COUNTER = re.compile(r"(\d+)\s+chosen")


def tag_labels() -> set:
    proc = subprocess.run(
        ["python", "-I", "tests/hosted/mgmt_sql.py",
         "select label_en from app.interest_tags where active"],
        capture_output=True, text=True,
    )
    try:
        return {row["label_en"] for row in json.loads(proc.stdout or "[]")}
    except Exception:
        return set()


def counter(nodes) -> int:
    """How many the SCREEN says are chosen, or -1 if it is not in view."""
    for desc, *_ in nodes:
        found = COUNTER.search(desc)
        if found:
            return int(found.group(1))
    return -1


def to_top():
    device_ui._adb("shell", "input", "swipe", "540", "900", "540", "1900", "400")


def main() -> int:
    wanted = int(sys.argv[1]) if len(sys.argv) > 1 else 3
    tags = tag_labels()
    if not tags:
        print("FAIL: no interest taxonomy to choose from", file=sys.stderr)
        return 1

    chosen, tried = [], set()
    for _ in range(wanted * 6):   # room to retry and to scroll
        if len(chosen) == wanted:
            break

        nodes = device_ui.dump()
        before = counter(nodes)

        target = None
        for desc, x1, y1, x2, y2 in nodes:
            label = desc.splitlines()[0].strip()
            if label in tags and label not in tried:
                target = (label, (x1 + x2) // 2, (y1 + y2) // 2)
                break

        if target is None:
            # Nothing new in view: move down a screenful and look again.
            device_ui._adb("shell", "input", "swipe", "540", "1600", "540", "900", "400")
            continue

        label, x, y = target
        tried.add(label)
        device_ui._adb("shell", "input", "tap", str(x), str(y))

        nodes = device_ui.dump()
        after = counter(nodes)
        if after == -1:
            # The counter scrolled out of view; bring it back rather than
            # guessing whether the tap worked.
            to_top()
            after = counter(device_ui.dump())

        if after > before:
            chosen.append(label)

    if len(chosen) != wanted:
        print(f"FAIL: chose {len(chosen)} of {wanted}", file=sys.stderr)
        for label in chosen:
            print(f"  chosen: {label}", file=sys.stderr)
        return 1

    to_top()
    print("\n".join(chosen))
    return 0


if __name__ == "__main__":
    sys.exit(main())
