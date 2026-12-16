"""Exercise new and upgraded ledgers on the disposable English Android CI emulator."""

import argparse
import os
import re
import subprocess
import time
import xml.etree.ElementTree as ET
from pathlib import Path

PACKAGE = "com.example.pennypilot"


def adb(*args):
    return subprocess.check_output(["adb", *args], timeout=45)


def screen(name):
    Path(f"{name}.png").write_bytes(adb("exec-out", "screencap", "-p"))


def wait_for(label):
    for _ in range(10):
        time.sleep(1)
        raw = adb("exec-out", "uiautomator", "dump", "/dev/tty")
        if b"</hierarchy>" not in raw:
            continue
        tree = ET.fromstring(raw.split(b"</hierarchy>")[0] + b"</hierarchy>")
        if label == "Merchant":
            # Android may expose an empty field's hint only to the keyboard.
            fields = [node for node in tree.iter("node")
                      if node.get("package") == PACKAGE
                      and node.get("class") == "android.widget.EditText"]
            if len(fields) == 2:
                return fields[1]
        for node in tree.iter("node"):
            if node.get("package") != PACKAGE:
                continue
            if any(label in node.get(attr, "") for attr in ("text", "content-desc")):
                return node
    screen("missing-control")
    raise AssertionError(f"Could not find {label}")


def tap(label):
    bounds = wait_for(label).get("bounds")
    left, top, right, bottom = map(int, re.findall(r"\d+", bounds))
    adb("shell", "input", "tap", str((left + right) // 2), str((top + bottom) // 2))


def record_purchase(merchant):
    tap("Add Entry")
    wait_for("Save Transaction")
    # The amount field gets focus as soon as the sheet opens.
    adb("shell", "input", "text", "12.50")
    tap("Merchant")
    time.sleep(1)
    adb("shell", "input", "text", merchant)
    wait_for(merchant)
    screen(f"entry-{merchant}")
    tap("Save Transaction")
    wait_for("Recent Transactions")
    wait_for(merchant)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--seed", action="store_true")
    args = parser.parse_args()
    upgraded = os.environ.get("UPGRADE_TEST") == "true"
    if not upgraded:
        tap("Get Started")
        wait_for("No entries this month")
        screen("home-empty")
    if args.seed:
        record_purchase("CornerMarket")
        wait_for("12.50")
        screen("before-update")
        return
    if upgraded:
        wait_for("CornerMarket")
        wait_for("12.50")
        screen("after-update")
    record_purchase("Netflix")
    adb("shell", "am", "force-stop", PACKAGE)
    adb("shell", "am", "start", "-W", "-n", PACKAGE + "/.MainActivity")
    wait_for("Netflix")
    wait_for("12.50")
    wait_for("Entertainment")
    screen("home-restarted")
    tap("Scan Receipt")
    tap("Try a sample receipt")
    wait_for("Preview only")
    wait_for("Harbor Market")
    screen("scanner")
    adb("shell", "input", "swipe", "530", "1700", "530", "800", "500")
    wait_for("18.75")
    screen("scanner-total")
    adb("shell", "input", "keyevent", "4")
    tap("Insights")
    wait_for("Daily spending")
    wait_for("25.00" if upgraded else "12.50")
    screen("insights")
    print("Saved purchase verified after cold restart and in Insights")
    if upgraded:
        # Exercise the provider handoff on a clean emulator with no account.
        # Never submit credentials or attempt to grant Google consent in CI.
        tap("Home")
        tap("More options")
        tap("Connect Email")
        wait_for("Use a Google app password")
        screen("gmail-options")
        tap("Connect Gmail")
        time.sleep(6)
        screen("gmail-sign-in")
        focus = adb("shell", "dumpsys", "window", "windows")
        if any(b"com.google.android.gms" in line for line in focus.splitlines()
               if b"mCurrentFocus" in line or b"mFocusedApp" in line):
            print("Google Play services opened for account selection")
        else:
            print("::notice::Inspect the Google sign-in handoff screenshot")
        adb("shell", "pidof", PACKAGE)



if __name__ == "__main__":
    main()
