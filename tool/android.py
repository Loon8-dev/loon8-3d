#!/usr/bin/env python3
# SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
# SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
# SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
# SPDX-License-Identifier: Apache-2.0
"""Find, boot and drive the Android device for the app Makefile.

`make run-android` and `make install-android` need a device that is connected
and booted. This helper prints the serial to use, starting the first available
emulator when none is running and waiting for Android to finish booting. adb
and the SDK are resolved from PATH / ANDROID_HOME, never a fixed path.

Usage:
    python3 tool/android.py device            # print the device serial
    python3 tool/android.py install <apk>     # install the APK and open it
"""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACKAGE = "dev.loon8.loon8_3d"
ACTIVITY = f"{PACKAGE}/.MainActivity"


def android_sdk() -> Path | None:
    for key in ("ANDROID_HOME", "ANDROID_SDK_ROOT"):
        value = os.environ.get(key)
        if value and Path(value).is_dir():
            return Path(value)
    for candidate in (
        Path.home() / "Android" / "Sdk",
        Path.home() / "Library" / "Android" / "sdk",
        Path("/usr/lib/android-sdk"),
    ):
        if candidate.is_dir():
            return candidate
    return None


def adb_bin() -> str:
    sdk = android_sdk()
    if sdk is not None:
        adb = sdk / "platform-tools" / "adb"
        if adb.is_file():
            return str(adb)
    found = shutil.which("adb")
    if found:
        return found
    raise SystemExit(
        "android: adb not found. Set ANDROID_HOME, or put platform-tools on PATH."
    )


def emulator_bin() -> str | None:
    """The SDK's emulator binary, or None when it is not installed."""
    sdk = android_sdk()
    if sdk is not None:
        emulator = sdk / "emulator" / "emulator"
        if emulator.is_file():
            return str(emulator)
    return shutil.which("emulator")


def run(cmd: list[str], **kwargs) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, check=False, **kwargs)


def output(cmd: list[str]) -> str:
    res = run(cmd, capture_output=True, text=True)
    return res.stdout if res.returncode == 0 else ""


def devices(adb: str) -> list[str]:
    lines = output([adb, "devices"]).splitlines()[1:]
    return [
        line.split("\t")[0]
        for line in lines
        if "\tdevice" in line and line.split("\t")[0]
    ]


def emulator_id() -> str | None:
    """The first Android AVD in `flutter emulators`, or None."""
    for line in output(["flutter", "emulators"]).splitlines():
        parts = [p.strip() for p in line.split("\u2022")]
        if len(parts) >= 4 and parts[0] and not parts[0].startswith("Id"):
            if parts[3] == "android":
                return parts[0]
    return None


def wait_booted(adb: str, serial: str, timeout: float = 180.0) -> None:
    """Wait until Android reports boot complete, then dismiss the lock screen."""
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        state = output([adb, "-s", serial, "shell", "getprop", "sys.boot_completed"])
        if state.strip() == "1":
            run([adb, "-s", serial, "shell", "input", "keyevent", "82"])
            return
        time.sleep(2.0)
    raise SystemExit(
        f"android: {serial} did not finish booting in {int(timeout)} s. "
        "Check the emulator window and retry."
    )


def ensure_device(adb: str) -> str:
    """A connected device serial, starting the first AVD when none is running."""
    connected = devices(adb)
    if connected:
        serial = connected[0]
        if serial.startswith("emulator-"):
            wait_booted(adb, serial)
        return serial

    avd = emulator_id()
    if avd is None:
        raise SystemExit(
            "android: no device is connected and no Android emulator is "
            "available. Connect a device, or create one with "
            "`flutter emulators --create`."
        )
    print(f"android: launching emulator {avd}", flush=True)
    emulator = emulator_bin()
    if emulator is not None:
        # The host GPU is the stable renderer: the software modes (swiftshader,
        # swangle, guest) crash the emulator when Flutter GPU starts drawing.
        # `LOON8_EMULATOR_GPU` overrides the mode (host, swiftshader_indirect,
        # swangle_indirect, guest, auto, off).
        gpu = os.environ.get("LOON8_EMULATOR_GPU", "host")
        subprocess.Popen(
            [
                emulator,
                "-avd",
                avd,
                "-gpu",
                gpu,
                "-no-snapshot",
                "-no-audio",
            ],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
    else:
        subprocess.Popen(
            ["flutter", "emulators", "--launch", avd],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
    deadline = time.monotonic() + 120.0
    while time.monotonic() < deadline:
        connected = devices(adb)
        if connected:
            serial = connected[0]
            wait_booted(adb, serial)
            return serial
        time.sleep(2.0)
    raise SystemExit(
        f"android: {avd} did not appear in adb within 120 s. Run "
        f"`flutter emulators --launch {avd}` by hand and retry."
    )


def cmd_device() -> int:
    adb = adb_bin()
    print(ensure_device(adb))
    return 0


def cmd_install(apk: str) -> int:
    adb = adb_bin()
    serial = ensure_device(adb)
    apk_path = Path(apk)
    if not apk_path.is_absolute():
        apk_path = ROOT / apk_path
    if not apk_path.is_file():
        raise SystemExit(
            f"android: no APK at {apk}. Build it first with `make android`."
        )
    print(f"android: installing {apk_path.name} on {serial}", flush=True)
    if run([adb, "-s", serial, "install", "-r", str(apk_path)]).returncode != 0:
        return 1
    started = run([
        adb,
        "-s",
        serial,
        "shell",
        "am",
        "start",
        "-a",
        "android.intent.action.MAIN",
        "-c",
        "android.intent.category.LAUNCHER",
        "-n",
        ACTIVITY,
    ])
    if started.returncode == 0:
        print(f"android: started {ACTIVITY} on {serial}", flush=True)
    return started.returncode


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[1] in {"-h", "--help"}:
        print(__doc__.strip())
        return 0
    command, rest = argv[1], argv[2:]
    if command == "device":
        return cmd_device()
    if command == "install":
        if not rest:
            raise SystemExit("android: install needs an APK path")
        return cmd_install(rest[0])
    raise SystemExit(f"android: unknown command {command!r}")


if __name__ == "__main__":
    sys.exit(main(sys.argv))
