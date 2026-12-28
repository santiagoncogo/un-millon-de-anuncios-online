"""Exercise both banner actions on the lab-only API 35 emulator. No login."""

import re
import sys
import struct
import subprocess
import time
from pathlib import Path

LAB = "com.unmillondeanuncios.app.lab"
ACTIVITY = LAB + "/com.unmillondeanuncios.app.MainActivity"
JOIN = "https://play.google.com/apps/testing/com.unmillondeanuncios.app"
STORE = "https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app"
PLAY = "com.android.vending"


def adb(*args):
    return subprocess.check_output(["adb", *map(str, args)], timeout=25)


def shell(*args):
    return adb("shell", *args).decode(errors="replace")


def lab_in_front():
    return any("mCurrentFocus=" in s and LAB + "/" in s
               for s in shell("dumpsys", "window").splitlines())


def resume_lab():
    # A new browser or Play task can have its own first-run welcome screen.
    # Bring the lab activity to the foreground without clicking in other apps.
    # am start -W may wait for a fresh launch even if the existing task
    # has already resumed. Check the foreground window directly instead.
    shell("am", "start", "--activity-reorder-to-front", "-n", ACTIVITY)
    for attempt in range(32):
        time.sleep(1)
        if lab_in_front():
            time.sleep(1)
            if lab_in_front():
                return
        if attempt == 12:
            shell("input", "keyevent", "HOME")
            time.sleep(2)
            shell("am", "start", "-n", ACTIVITY)
    raise AssertionError("Could not restore the lab activity")


def scan(raw):
    # Android's raw screencap is RGBA/RGBX; skip the API-dependent header.
    w, h, fmt = struct.unpack_from("<III", raw)
    offset = len(raw) - w * h * 4
    assert fmt in (1, 2) and offset in (12, 16) and h > w, (w, h, fmt, offset)
    rows = {JOIN: [], STORE: []}
    red_height = 0
    for y in range(h // 12, h * 94 // 100):
        def pixel(x):
            i = offset + 4 * (y * w + x * w // 100)
            return raw[i:i+3]

        # Both red side gutters must be visible, so other white backgrounds
        # and green controls in the navigation bars cannot be tapped.
        def gutter(side):
            return any(r > 130 and g < 65 and b < 95
                       for r, g, b in (pixel(x) for x in side))
        if not (gutter(range(3, 11)) and gutter(range(90, 98))):
            continue
        red_height += 1
        colors = [pixel(x) for x in (13, 17, 21, 26, 74, 79, 83, 87)]
        if sum(r < 28 and 80 < g < 132 and 35 < b < 85 for r, g, b in colors) >= 5:
            rows[JOIN].append(y)
        if sum(min(c) > 237 for c in colors) >= 5:
            rows[STORE].append(y)

    def center(lines):
        # Allow short gaps from text/icons, reject partial or very tall bands.
        bands = []
        for y in lines:
            if not bands or y - bands[-1][1] > w * .016:
                bands.append([y, y])
            bands[-1][1] = y
        valid = [(end - start, (start + end) // 2) for start, end in bands
                 if .055 * w < end - start < .21 * w]
        return max(valid)[1] if valid else None

    return w, h, red_height, {url: center(lines) for url, lines in rows.items()}


def find_button(url):
    for attempt in range(6):
        assert lab_in_front(), "Refusing to interact with a different application"
        w, h, red, targets = scan(adb("exec-out", "screencap"))
        print("Banner visible red rows:", red, "join:", targets[JOIN], "store:", targets[STORE])
        if red > w * .13 and targets[url] is not None:
            assert not all(targets.values()) or targets[JOIN] < targets[STORE]
            return w // 2, targets[url]
        if attempt:
            # Move in small increments when only one of the buttons fits.
            up = not (url == JOIN and targets[STORE])
            start, end = (70, 50) if up else (44, 64)
            shell("input", "swipe", w // 2, h * start // 100, w // 2, h * end // 100, 650)
        time.sleep(1.5)
    raise AssertionError("Missing red banner or expected button: " + url)


def verify_intent(url):
    for _ in range(6):
        time.sleep(.8)
        logs = adb("logcat", "-d", "-s", "ActivityTaskManager:I").decode(errors="replace")
        for source in (logs, shell("dumpsys", "activity", "activities"),
                       shell("dumpsys", "activity", "starter")):
            for line in source.splitlines():
                if not re.search(r"dat=" + re.escape(url) + r"(?=\s|\}|$)", line):
                    continue
                if "android.intent.action.VIEW" not in line:
                    continue
                if url == STORE and not any(t in line for t in ("pkg=" + PLAY, "cmp=" + PLAY + "/")):
                    continue
                print("Verified Android VIEW:", url, PLAY if url == STORE else "testing")
                return
    raise AssertionError("Android did not confirm the exact VIEW destination: " + url)


def main():
    assert any(shell("getprop", key).strip() == "1"
               for key in ("ro.kernel.qemu", "ro.boot.qemu")), "Lab emulator only"
    if "--installed" in sys.argv:
        # Serve the old release from the lab fixture, as if an offline cache
        # still held the previous announcement. Only the browser may render it.
        for i in range(3):
            assert lab_in_front()
            w, h, red, _ = scan(adb("exec-out", "screencap"))
            print("Installed app: red banner rows =", red)
            assert red < w * .12, "Tester banner leaked to Android"
            Path("screens", f"02-installed-{i}.png").write_bytes(adb("exec-out", "screencap", "-p"))
            if i < 2:
                shell("input", "swipe", w // 2, h * 69 // 100, w // 2, h * 47 // 100, 600)
                time.sleep(1.5)
        return
    for url, name in ((STORE, "03-banner-store"), (JOIN, "02-banner")):
        x, y = find_button(url)
        Path("screens", name + ".png").write_bytes(adb("exec-out", "screencap", "-p"))
        assert lab_in_front()
        adb("logcat", "-c")
        shell("input", "tap", x, y)
        verify_intent(url)
        if url == STORE:
            resume_lab()


if __name__ == "__main__":
    main()
