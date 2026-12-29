#!/usr/bin/env python3
"""Adjust the generated Embed Watch Content phase for current Xcode.

XcodeGen versions without the Xcode 16+ watch embedding fix place single-target
watchOS apps in Watch/. Current Xcode expects them in PlugIns/. This script only
rewrites copy-phase blocks whose comment/name is Embed Watch Content.
"""

import re
import sys
from pathlib import Path

project_file = Path(sys.argv[1] if len(sys.argv) > 1 else "HRVTracker.xcodeproj/project.pbxproj")
if not project_file.exists():
    raise SystemExit(0)

text = project_file.read_text()
block_pattern = re.compile(r"[A-Fa-f0-9]+ /\* Embed Watch Content \*/ = \{.*?\n\t\t\};", re.DOTALL)


def patch_block(match: re.Match[str]) -> str:
    block = match.group(0)
    block = block.replace('dstPath = "$(CONTENTS_FOLDER_PATH)/Watch";', 'dstPath = "";')
    block = block.replace("dstSubfolderSpec = 16;", "dstSubfolderSpec = 13;")
    return block


patched = block_pattern.sub(patch_block, text)
if patched != text:
    project_file.write_text(patched)
