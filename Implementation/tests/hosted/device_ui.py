"""Read the device's accessibility tree so a capture can assert its own state.

Why this exists: three separate evidence captures in this milestone were wrong
because a tap "succeeded" (adb always reports success) while landing somewhere
else -- twice because a DISPLAYED coordinate (900x2000 screenshot) was used as a
DEVICE coordinate (1080x2400 screen), and once because a partner call failed and
the screen simply never changed. A screenshot taken after a tap command is not
evidence that the tap did anything.

So: resolve controls by their SEMANTIC LABEL, which is also the thing an
accessible user acts on, and assert the expected state before the shutter. The
bounds in a uiautomator dump are already device pixels, so nothing here has to
know about the display scale factor at all.

Usage:
  python -I device_ui.py labels
  python -I device_ui.py find   "<substring>"      -> "<x> <y>", exit 1 if absent
  python -I device_ui.py assert "<substring>" ...  -> exit 1 unless ALL present
  python -I device_ui.py absent "<substring>" ...  -> exit 1 unless ALL absent
  python -I device_ui.py tap    "<substring>"      -> resolve, then tap its centre
  python -I device_ui.py check  <x> <y> "<sub>"    -> exit 1 unless (x,y) is inside it
"""

import re
import subprocess
import sys
import time

_NODE = re.compile(
    r'content-desc="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"'
)


def _adb(*args: str) -> str:
    out = subprocess.run(
        ["powershell", "-c", "& adb " + " ".join(args)],
        capture_output=True, text=True, errors="replace",
    )
    return out.stdout


def dump():
    # NEVER READ A STALE TREE (M11-F, 2026-11-19; rule 58 — the harness was wrong). The dump's
    # result was never checked, and `cat` read whatever ui.xml held. On a live-video call surface
    # `uiautomator dump` often fails ("could not get idle state") because the frame never settles,
    # so the PREVIOUS screen's tree was read — the calling screen, without Mute — and reported as
    # "no Mute control" while the capture showed Mute on screen. Now the old file is removed first,
    # the dump must report success, it is retried up to four times, and if the tree still cannot be
    # read the run says so (exit 3) instead of asserting against an old screen. No assertion is
    # relaxed: a control that is truly absent from a fresh tree still fails.
    for _ in range(4):
        _adb("shell", "rm", "-f", "/sdcard/ui.xml")
        if "dumped to" in _adb("shell", "uiautomator", "dump", "/sdcard/ui.xml"):
            break
    else:
        sys.stderr.write("UI TREE UNREADABLE: uiautomator dump failed four times\n")
        sys.exit(3)
    xml = _adb("shell", "cat", "/sdcard/ui.xml")
    nodes = []
    for m in _NODE.finditer(xml):
        desc = (m.group(1).replace("&#10;", "\n").replace("&amp;", "&")
                .replace("&quot;", '"'))
        if not desc.strip():
            continue
        x1, y1, x2, y2 = (int(g) for g in m.groups()[1:])
        nodes.append((desc, x1, y1, x2, y2))
    return nodes


def fields():
    """Text fields, by the label they announce.

    An empty text field has no `text` and no `content-desc`, so it is invisible
    to `dump()` — which is why the harness used to infer a field's position
    from the gap between the label above it and the control below it, and why
    that silently missed on the verification-code screen and reported itself as
    a refused code.

    Flutter publishes a field's accessibility label as the Android node's
    **hint**, which is what a screen reader announces for an empty field. So
    the field is findable exactly, and nothing has to be guessed.
    """
    xml = _adb("shell", "cat", "/sdcard/ui.xml")
    found = []
    for m in re.finditer(r"<node[^>]*>", xml):
        tag = m.group(0)
        if 'class="android.widget.EditText"' not in tag:
            continue
        hint = re.search(r'hint="([^"]*)"', tag)
        bounds = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
        if hint is None or bounds is None or not hint.group(1).strip():
            continue
        label = (hint.group(1).replace("&#10;", "\n").replace("&amp;", "&")
                 .replace("&quot;", '"'))
        x1, y1, x2, y2 = (int(g) for g in bounds.groups())
        found.append((label, x1, y1, x2, y2))
    return found


def _below(nodes, header):
    """Restrict to what sits under a section header.

    The lobby repeats "Would You Rather. Invite to play" once per match, and
    which row is which depends on whether an IN PROGRESS section is present --
    the layout shifts by a whole group. Picking that row by coordinate is how a
    run once invited Chemistry Cards while reporting Would You Rather.
    """
    hit = _find(nodes, header)
    if hit is None:
        return []
    return [n for n in nodes if n[2] >= hit[4]]


def _find(nodes, needle):
    # Smallest matching node wins: the root carries a merged description of the
    # whole screen, so a naive first-match would resolve every label to 540,1200.
    hits = [n for n in nodes if needle.lower() in n[0].lower()]
    if not hits:
        return None

    # AN EXACT LABEL BEATS A LONGER ONE THAT CONTAINS IT, whatever their sizes.
    #
    # FOUND ON A DEVICE. Would You Rather shows a reading line, "Lock it in when
    # you are sure", above a button labelled "Lock it in". The reading line is
    # the physically smaller node, so "smallest wins" tapped the sentence —
    # silently, because a tap on a label does nothing and adb reports success
    # either way. Size is the right tie-break between a node and its parent; it
    # is the wrong one between two unrelated nodes.
    want = needle.strip().lower()
    exact = [
        n for n in hits
        if any(part.strip().lower() == want for part in n[0].split(chr(10)))
    ]
    pool = exact or hits
    return min(pool, key=lambda n: (n[3] - n[1]) * (n[4] - n[2]))


def _focus_line() -> str:
    out = _adb("shell", "dumpsys", "window")
    return next((l for l in out.splitlines() if "mCurrentFocus" in l), "")


def _twinnin_in_front() -> bool:
    """True only when Twinnin holds WINDOW FOCUS (not merely the top activity: a shade or dialog can sit over it)."""
    return "ca.twinnin.twinnin/" in _focus_line()


# The ONE non-Twinnin window a harness may act on: the system "isn't responding" dialog the emulator raises after a
# fresh install, which every journey dismisses as housekeeping. Only its two buttons, only assert/tap, never a print.
_ANR_BUTTONS = {"close app", "wait"}


def _system_anr_dialog() -> bool:
    return "Not Responding" in _focus_line()


def main() -> int:
    cmd, args = sys.argv[1], sys.argv[2:]
    # `dismiss-anr`: taps Wait (else Close app) ONLY when the system not-responding dialog holds focus; otherwise does
    # nothing. A harness must never send "Wait" into the app itself — the substring matched app text and navigated.
    if cmd == "dismiss-anr":
        if not _system_anr_dialog():
            print("ok dismiss-anr: no dialog")
            return 0
        nodes = dump()
        hit = _find(nodes, "Wait") or _find(nodes, "Close app")
        if hit is None:
            return 1
        _, x1, y1, x2, y2 = hit
        _adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        print("ok dismiss-anr: dismissed")
        return 0
    # PRIVACY GUARD (M11-G, 2026-11-24). A run tapped "Continue" while Twinnin was not the screen it expected, the
    # substring matched "Continue with Google", Chrome's account chooser opened, and the FAILURE DIAGNOSTICS below then
    # printed that screen's labels — the device owner's real account names and addresses — into a run log. So:
    #   * nothing is read, asserted, tapped or printed unless Twinnin holds window focus;
    #   * a refusal names only that another app is in front — never its contents.
    if not _twinnin_in_front():
        if (cmd in ("assert", "tap") and len(args) == 1 and args[0].strip().lower() in _ANR_BUTTONS
                and _system_anr_dialog()):
            hit = _find(dump(), args[0])
            if hit is None:
                return 1
            _, x1, y1, x2, y2 = hit
            if cmd == "tap":
                _adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
            print(f"ok {cmd} [{args[0]}] on the system not-responding dialog")
            return 0
        print("FAIL: Twinnin does not hold window focus — another app's screen is never read, tapped or printed",
              file=sys.stderr)
        return 1
    nodes = dump()

    # `--under <header>` narrows every lookup to the rows below that header.
    if len(args) >= 2 and args[0] == "--under":
        nodes, args = _below(nodes, args[1]), args[2:]

    # `scroll-to <label>` — swipes down the page then back up, at most sixteen times, until the label is on screen. Each swipe
    # re-checks that Twinnin still holds focus (a swipe must never land on another app).
    if cmd == "scroll-to" and len(args) == 1:
        # Down the page first, then back up: the label may be above or below what is showing.
        for i in range(24):
            if _find(nodes, args[0]) is not None:
                print(f"ok scroll-to [{args[0]}]")
                return 0
            if not _twinnin_in_front():
                print("FAIL: Twinnin lost focus while scrolling", file=sys.stderr)
                return 1
            # A SLOW, SHORT drag (no fling), then a pause: a fling carried the list past the row between two reads.
            y1, y2 = ("1500", "1100") if i < 12 else ("1100", "1500")
            _adb("shell", "input", "swipe", "540", y1, "540", y2, "900")
            time.sleep(1.0)
            nodes = dump()
        print(f"FAIL scroll-to: [{args[0]}] not found", file=sys.stderr)
        return 1

    if cmd == "labels":
        for desc, x1, y1, x2, y2 in nodes:
            print(f"{(x1+x2)//2:5d},{(y1+y2)//2:5d}  [{x1},{y1}][{x2},{y2}]  "
                  f"{desc.replace(chr(10), ' / ')}")
        return 0

    if cmd in ("assert", "absent"):
        bad = [a for a in args
               if (_find(nodes, a) is None) == (cmd == "assert")]
        if bad:
            print(f"FAIL {cmd}: {bad}", file=sys.stderr)
            for desc, *_ in nodes:
                print(f"  on screen: {desc.replace(chr(10), ' / ')}",
                      file=sys.stderr)
            return 1
        print(f"ok {cmd} {args}")
        return 0

    # `field <after>` — where the one editable field below a known label is.
    #
    # Flutter does not expose a text field's bounds as a labelled node, so a
    # harness that wants to type has only coordinates. Hard-coding them is how
    # a run typed an email address into a segmented control and then reported
    # that provisioning had failed. This computes the gap instead: the space
    # between the label above the field and the control below it.
    if cmd == "field":
        # ONE ARGUMENT: the field's own accessibility label. Since the account
        # screens label their fields (they should have anyway -- a text field
        # with no label is read out as "edit box"), the field IS a node and
        # there is nothing to infer. This is the path to prefer.
        if len(args) == 1:
            # Searched among TEXT FIELDS, never among labels: "Email address"
            # also appears inside the sentence about signing in with Google,
            # and tapping a paragraph is how this goes wrong quietly.
            hit = _find(fields(), args[0])
            if hit is None:
                print(f"FAIL: no field labelled {args[0]!r}", file=sys.stderr)
                for label, *_ in fields():
                    print(f"  field on screen: {label}", file=sys.stderr)
                for desc, *_ in nodes:
                    print(f"  on screen: {desc.replace(chr(10), ' / ')}",
                          file=sys.stderr)
                return 1
            _, x1, y1, x2, y2 = hit
            print(f"{(x1 + x2) // 2} {(y1 + y2) // 2}")
            return 0

        # TWO ARGUMENTS: the old inference, for fields that still carry no
        # label. Kept because not every screen has been given one yet, and
        # documented as the lesser path: NO fraction of the gap is reliable.
        # On the verification-code screen the field occupied roughly 30% to 46%
        # of it -- the midpoint landed below the field and a quarter landed
        # above it. Label the field instead.
        above = _find(nodes, args[0])
        below = _find(nodes, args[1]) if len(args) > 1 else None
        if above is None or below is None:
            print(f"FAIL: cannot locate the field between {args!r}", file=sys.stderr)
            for desc, *_ in nodes:
                print(f"  on screen: {desc.replace(chr(10), ' / ')}", file=sys.stderr)
            return 1
        top, bottom = above[4], below[2]
        if bottom - top < 20:
            print("FAIL: no room for a field between those two", file=sys.stderr)
            return 1

        # NOT THE MIDPOINT OF THE GAP. A field sits immediately below its own
        # label; whatever else is in the gap is BELOW the field, not above it.
        # On the verification-code screen the gap holds a ~56 px field and then
        # a 56 px spacer, so the midpoint lands just under the field, in empty
        # space — three runs were spent on an email allowance of two an hour
        # before that was the suspicion.
        #
        # So: a quarter of the way down the gap. A fraction rather than a fixed
        # offset, because these are DEVICE pixels — a 28 px nudge is a third of
        # a field on a phone and a sliver on a tablet. A quarter is inside the
        # field both when the gap is field-then-spacer and when the gap is all
        # field.
        y = top + max(10, (bottom - top) // 4)
        print(f"{(above[1] + above[3]) // 2} {y}")
        return 0

    if cmd in ("find", "tap"):
        hit = _find(nodes, args[0])
        if hit is None:
            print(f"FAIL: no node matching {args[0]!r}", file=sys.stderr)
            for desc, *_ in nodes:
                print(f"  on screen: {desc.replace(chr(10), ' / ')}",
                      file=sys.stderr)
            return 1
        _, x1, y1, x2, y2 = hit
        cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
        if cmd == "tap":
            _adb("shell", "input", "tap", str(cx), str(cy))
        print(f"{cx} {cy}")
        return 0

    if cmd == "check":
        x, y, needle = int(args[0]), int(args[1]), args[2]
        hit = _find(nodes, needle)
        if hit is None:
            print(f"FAIL: no node matching {needle!r}", file=sys.stderr)
            return 1
        _, x1, y1, x2, y2 = hit
        if not (x1 <= x <= x2 and y1 <= y <= y2):
            print(f"FAIL: ({x},{y}) is outside {needle!r} "
                  f"[{x1},{y1}][{x2},{y2}]", file=sys.stderr)
            return 1
        print(f"ok ({x},{y}) is inside {needle!r}")
        return 0

    print(f"unknown command {cmd!r}", file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
