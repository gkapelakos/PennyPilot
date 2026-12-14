"""Exercise a fresh ledger on the disposable English Android CI emulator."""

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


def main():
    tap("Get Started")
    wait_for("No entries this month")
    screen("home-empty")
    tap("Add Entry")
    wait_for("Save Transaction")
    # The amount field gets focus as soon as the sheet opens.
    adb("shell", "input", "text", "12.50")
    tap("Merchant")
    time.sleep(1)
    adb("shell", "input", "text", "Netflix")
    wait_for("Netflix")
    screen("entry")
    tap("Save Transaction")
    wait_for("Netflix")
    adb("shell", "am", "force-stop", PACKAGE)
    adb("shell", "am", "start", "-W", "-n", PACKAGE + "/.MainActivity")
    wait_for("Netflix")
    wait_for("12.50")
    wait_for("Entertainment")
    screen("home-restarted")
    tap("Insights")
    wait_for("Daily spending")
    wait_for("12.50")
    screen("insights")
    print("Saved purchase verified after cold restart and in Insights")


if __name__ == "__main__":
    main()
