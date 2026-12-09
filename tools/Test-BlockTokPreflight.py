#!/usr/bin/env python3
"""Read-only BlockTok packaging checks. Never installs, signs or runs an app."""

import argparse
import hashlib
import plistlib
import re
import struct
import sys
import zipfile
from pathlib import Path, PurePosixPath

ARM64 = 0x0100000C
IOS = 2
DYLIB = 6
EXECUTABLE = 2
MAX_COMMAND_BYTES = 4 * 1024 * 1024


def macho(stream):
    magic = stream.read(4)
    if magic not in (b"\xcf\xfa\xed\xfe", b"\xfe\xed\xfa\xcf"):
        raise ValueError("Expected a thin 64-bit Mach-O.")
    order = "<" if magic[0] == 0xCF else ">"
    header = stream.read(28)
    if len(header) != 28:
        raise ValueError("Truncated Mach-O header.")
    cpu, _, kind, count, size, _, _ = struct.unpack(order + "7I", header)
    if count > size // 8 or size > MAX_COMMAND_BYTES:
        raise ValueError("Invalid Mach-O command table.")
    data = stream.read(size)
    if len(data) != size:
        raise ValueError("Truncated Mach-O command table.")
    platform, encrypted, offset = None, None, 0
    for _ in range(count):
        if offset + 8 > size:
            raise ValueError("Truncated Mach-O load command.")
        cmd, length = struct.unpack_from(order + "2I", data, offset)
        if length < 8 or length % 4 or offset + length > size:
            raise ValueError("Invalid Mach-O load command length.")
        if cmd == 0x32 and length >= 24:  # LC_BUILD_VERSION
            platform = struct.unpack_from(order + "I", data, offset + 8)[0]
        elif cmd == 0x25 and length >= 16 and platform is None:  # LC_VERSION_MIN_IPHONEOS
            platform = IOS
        elif cmd in (0x21, 0x2C) and length >= 20:  # LC_ENCRYPTION_INFO(_64)
            encrypted = bool(struct.unpack_from(order + "I", data, offset + 16)[0])
        offset += length
    if offset != size:
        raise ValueError("Mach-O command count does not match its table.")
    return cpu, kind, platform, encrypted


def check_dylib(path, checksum):
    if checksum:
        fields = checksum.read_text(encoding="ascii").split()
        if len(fields) != 2 or fields[1] not in ("BlockTok.dylib", "*BlockTok.dylib") or not re.fullmatch("[0-9a-fA-F]{64}", fields[0]):
            raise ValueError("Invalid BlockTok SHA256.txt.")
        with path.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        if digest != fields[0].lower():
            raise ValueError("The dylib does not match SHA256.txt.")
    with path.open("rb") as stream:
        cpu, kind, platform, _ = macho(stream)
    if (cpu, kind, platform) != (ARM64, DYLIB, IOS):
        raise ValueError("BlockTok must be an ARM64 dylib for a physical iPhone.")
    print("BlockTok: physical iPhone ARM64 dylib" + ("; SHA-256 matches." if checksum else "; checksum not supplied."))


def check_ipa(path, expected_version):
    with zipfile.ZipFile(path) as archive:
        plists = [n for n in archive.namelist() if re.fullmatch(r"Payload/[^/]+[.]app/Info[.]plist", n)]
        if len(plists) != 1:
            raise ValueError("Expected exactly one top-level app in the IPA.")
        if archive.getinfo(plists[0]).file_size > 1024 * 1024:
            raise ValueError("Unexpectedly large app Info.plist.")
        info = plistlib.loads(archive.read(plists[0]))
        version = info.get("CFBundleShortVersionString")
        bundle = info.get("CFBundleIdentifier")
        executable = info.get("CFBundleExecutable")
        directory = PurePosixPath(plists[0]).parent
        for value in (version, bundle, executable):
            if not isinstance(value, str) or not re.fullmatch(r"[A-Za-z0-9._+-]{1,180}", value):
                raise ValueError("Missing or invalid app metadata.")
        if not ("tiktok" in bundle.lower() or "musically" in bundle.lower() or "com.ss.iphone.ugc.ame" in bundle.lower()):
            raise ValueError("This bundle does not match BlockTok's TikTok bundle check.")
        if expected_version and version != expected_version:
            raise ValueError("IPA version does not match --expect-version.")
        with archive.open(str(directory / executable)) as stream:
            cpu, kind, platform, encrypted = macho(stream)
        if (cpu, kind, platform) != (ARM64, EXECUTABLE, IOS):
            raise ValueError("The main IPA binary is not a physical iPhone ARM64 executable.")
        if encrypted:
            raise ValueError("IPA main executable reports encryption. Do not use it for this test.")
        tweaks = sum(PurePosixPath(n).name.lower() == "blocktok.dylib" for n in archive.namelist() if n.startswith(str(directory) + "/"))
        if tweaks:
            raise ValueError("IPA already contains BlockTok.dylib. Start from the original source IPA.")
        print(f"IPA: TikTok {version}; physical iPhone ARM64; no BlockTok.dylib already embedded.")
        print("Main executable: " + ("marked unencrypted." if encrypted is False else "no encryption load command; encryption state not confirmed."))


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dylib", type=Path, required=True)
    parser.add_argument("--checksum", type=Path, required=True, help="SHA256.txt from the same BlockTok release")
    parser.add_argument("--ipa", type=Path)
    parser.add_argument("--expect-version", help="Expected TikTok version, e.g. 48.1.0")
    args = parser.parse_args(argv)
    if args.expect_version and not args.ipa:
        parser.error("--expect-version requires --ipa")
    try:
        check_dylib(args.dylib, args.checksum)
        if args.ipa:
            check_ipa(args.ipa, args.expect_version)
    except (OSError, KeyError, zipfile.BadZipFile, ValueError, plistlib.InvalidFileException) as exc:
        print(f"Preflight stopped: {exc}", file=sys.stderr)
        return 1
    print("Packaging checks passed. Signing, app launch and live account blocking were NOT tested.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

