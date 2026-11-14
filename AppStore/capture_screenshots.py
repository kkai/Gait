#!/usr/bin/env python3
"""Capture App Store screenshots for Gait and Gait Pro.

Gait's screenshot problem is data, not navigation. The simulator has no
pedometer and never has mobility samples, so every scene runs against the
`-GaitUIPreviewData` fixture seam rather than being driven through the UI. Two
states the app cannot otherwise be launched into are named with `-GaitUIScene`,
and Pro's tabs are reached with `-GaitProTab`. That means no synthetic taps at
all, and so no fb-idb dependency: the sibling puzzle apps needed one long-lived
idb process because chained shell invocations drop taps, and none of that
applies here.

Sizes are `APP_IPHONE_65` (1242x2688) and `APP_IPAD_PRO_3GEN_129` (2048x2732).
Deliberately **not** 6.9": uploads of `APP_IPHONE_67` are accepted by the API
and then never display in App Store Connect, which two prior projects here
discovered the hard way.

Everything is flattened to RGB before it is written. App Store artwork with an
alpha channel is rejected under ITMS-90717.

    python3 capture_screenshots.py [gait|gaitpro|all]
"""
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent
# Beside the project rather than in a session scratchpad: the previous path
# belonged to one Claude session and did not exist in the next.
DERIVED = ROOT.parent / "build" / "dd-shots"
PROJECT = ROOT.parent / "Gait.xcodeproj"

DEVICES = {
    # (udid, expected size). The iPhone must be an iOS 18 runtime: 1242x2688 is
    # an iPhone 11 Pro Max, which iOS 26 no longer offers.
    "iphone-65": ("BCB6EC16-DCF7-4985-839A-A36B45E890F7", (1242, 2688)),
    "ipad": ("6BAA0686-A30B-45E5-9335-0B45466D8F7C", (2048, 2732)),
}

APPS = {
    "gait": {
        "scheme": "Gait",
        "bundle": "de.kaikunze.Gait",
        "product": "Gait.app",
        "scenes": [
            ("01-today", []),
            ("02-goal", ["-GaitUIScene", "complete"]),
            ("03-walk", ["-GaitUIScene", "walk"]),
            # No tip-jar scene. StoreKit configuration is attached to the
            # *scheme*, and `simctl launch` bypasses it, so the sheet renders
            # its "App Store is not reachable" state. Leading a free app's
            # listing with the one screen that asks for money was the wrong
            # pitch anyway.
        ],
    },
    "gaitpro": {
        "scheme": "Gait Pro",
        "bundle": "de.kaikunze.Gait-Pro",
        "product": "Gait Pro.app",
        "scenes": [
            ("01-today", ["-GaitProTab", "today"]),
            ("02-mobility", ["-GaitProTab", "mobility"]),
            ("03-history", ["-GaitProTab", "history"]),
        ],
    },
}

BASE_ARGS = ["-GaitUIPreviewData", "1", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]


def run(*args, check=True):
    return subprocess.run(args, capture_output=True, text=True, check=check)


def boot(udid):
    """Boot the device *fresh*.

    The shutdown is not ceremony. iOS puts a "back to <app>" link in the status
    bar when one app launches over another, and `status_bar override` does not
    clear it — it sets the clock and the radios and leaves that alone. Captures
    made after any other app had been in the foreground carried "Just Hashi" and
    "Gait" back-links straight into the App Store listing. A cold boot has no
    previous app to return to.
    """
    subprocess.run(["xcrun", "simctl", "shutdown", udid], capture_output=True)
    subprocess.run(["xcrun", "simctl", "boot", udid], capture_output=True)
    run("xcrun", "simctl", "bootstatus", udid, "-b")


def build(app, udid):
    print(f"  building {app['scheme']}")
    run("xcodebuild", "-project", str(PROJECT), "-scheme", app["scheme"],
        "-destination", f"platform=iOS Simulator,id={udid}",
        "-derivedDataPath", str(DERIVED), "-configuration", "Debug", "build")
    return DERIVED / "Build/Products/Debug-iphonesimulator" / app["product"]


def capture(app, key, udid, expected, appearance, scene, extra, out_dir):
    """One shot. Reinstalls first: a stale UserDefaults scene from the previous
    capture would otherwise leak into this one."""
    run("xcrun", "simctl", "uninstall", udid, app["bundle"], check=False)
    run("xcrun", "simctl", "install", udid, str(app["_built"]))
    run("xcrun", "simctl", "ui", udid, "appearance", appearance)
    run("xcrun", "simctl", "status_bar", udid, "override",
        "--time", "9:41", "--batteryState", "charged", "--batteryLevel", "100",
        "--cellularMode", "active", "--cellularBars", "4", "--wifiBars", "3")
    run("xcrun", "simctl", "launch", udid, app["bundle"], *BASE_ARGS, *extra)
    time.sleep(6)

    out_dir.mkdir(parents=True, exist_ok=True)
    # App Store Connect orders screenshots by filename, so the number leads and
    # the light hero comes first. Dark follows the whole light sequence.
    index = int(scene.split("-")[0]) + (0 if appearance == "light" else 3)
    path = out_dir / f"{index:02d}-{appearance}-{scene.split('-', 1)[1]}.png"
    run("xcrun", "simctl", "io", udid, "screenshot", str(path))

    with Image.open(path) as image:
        size = image.size
        # No alpha, ever (ITMS-90717).
        image.convert("RGB").save(path)

    if size != expected:
        print(f"    WRONG SIZE {path.name}: {size}, expected {expected}", file=sys.stderr)
        return False
    print(f"    {path.name} {size[0]}x{size[1]}")
    return True


def main() -> int:
    which = sys.argv[1] if len(sys.argv) > 1 else "all"
    names = list(APPS) if which == "all" else [which]

    ok = True
    for name in names:
        app = dict(APPS[name])
        print(f"\n=== {app['scheme']}")
        for key, (udid, expected) in DEVICES.items():
            boot(udid)
            app["_built"] = build(app, udid)
            out_dir = ROOT / name / "screenshots" / key
            for appearance in ("light", "dark"):
                for scene, extra in app["scenes"]:
                    ok &= capture(app, key, udid, expected, appearance, scene, extra, out_dir)

    print("\nDone." if ok else "\nSome shots were the wrong size.", file=sys.stderr)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
