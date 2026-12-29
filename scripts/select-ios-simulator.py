#!/usr/bin/env python3
"""Print a stable xcodebuild destination for an available iPhone simulator."""

import json
import re
import subprocess
import sys


def version_key(version: str) -> tuple[int, ...]:
    return tuple(int(part) for part in re.findall(r"\d+", version))


try:
    output = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"], text=True)
    data = json.loads(output)
except (subprocess.CalledProcessError, json.JSONDecodeError) as error:
    raise SystemExit(f"利用可能なiOS Simulatorを取得できません: {error}")

candidates = []
for runtime, devices in data.get("devices", {}).items():
    match = re.search(r"iOS-(\d+(?:-\d+)*)", runtime)
    key = version_key(match.group(1).replace("-", ".")) if match else ()
    for device in devices:
        if device.get("isAvailable") and device.get("name", "").startswith("iPhone") and device.get("udid"):
            candidates.append((key, device["name"], device["udid"]))

if not candidates:
    raise SystemExit("利用可能なiPhone Simulatorがありません。XcodeでiOS Simulatorをインストールしてください。")

_, _, udid = sorted(candidates)[-1]
sys.stdout.write(f"platform=iOS Simulator,id={udid}")
