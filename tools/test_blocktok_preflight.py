import contextlib
import hashlib
import importlib.util
import io
import plistlib
import struct
import tempfile
import unittest
import zipfile
from pathlib import Path

spec = importlib.util.spec_from_file_location("preflight", Path(__file__).with_name("Test-BlockTokPreflight.py"))
preflight = importlib.util.module_from_spec(spec)
spec.loader.exec_module(preflight)


def binary(kind, platform=2, encrypted=False):
    commands = struct.pack("<6I", 0x32, 24, platform, 0, 0, 0)
    if kind == preflight.EXECUTABLE:
        commands += struct.pack("<6I", 0x2C, 24, 0, 0, int(encrypted), 0)
    return struct.pack("<8I", 0xFEEDFACF, preflight.ARM64, 0, kind, 2 if kind == preflight.EXECUTABLE else 1,
                       len(commands), 0, 0) + commands


class PreflightTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.dylib = root / "BlockTok.dylib"
        self.checksum = root / "SHA256.txt"
        self.ipa = root / "test.ipa"
        self.write_dylib()
        self.write_ipa()

    def write_dylib(self, platform=2):
        data = binary(preflight.DYLIB, platform)
        self.dylib.write_bytes(data)
        self.checksum.write_text(hashlib.sha256(data).hexdigest() + "  BlockTok.dylib\n", encoding="ascii")

    def write_ipa(self, *, version="48.1.0", encrypted=False, duplicate=False):
        with zipfile.ZipFile(self.ipa, "w") as archive:
            name = "Payload/TikTok.app/"
            archive.writestr(name + "Info.plist", plistlib.dumps({
                "CFBundleIdentifier": "com.zhiliaoapp.musically",
                "CFBundleShortVersionString": version,
                "CFBundleExecutable": "TikTok",
            }, fmt=plistlib.FMT_BINARY))
            archive.writestr(name + "TikTok", binary(preflight.EXECUTABLE, encrypted=encrypted))
            if duplicate:
                archive.writestr(name + "Frameworks/blocktok.dylib", b"already injected")

    def run_cli(self):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            status = preflight.main(["--dylib", str(self.dylib), "--checksum", str(self.checksum),
                                     "--ipa", str(self.ipa), "--expect-version", "48.1.0"])
        return status, out.getvalue() + err.getvalue()

    def test_valid_never_claims_runtime_success(self):
        code, message = self.run_cli()
        self.assertEqual(code, 0)
        self.assertIn("SHA-256 matches", message)
        self.assertIn("live account blocking were NOT tested", message)

    def test_corruption(self):
        self.dylib.write_bytes(b"wrong file")
        self.assertIn("does not match SHA256.txt", self.run_cli()[1])
        self.assertEqual(self.run_cli()[0], 1)

    def test_arm64_simulator_is_not_physical_ios(self):
        self.write_dylib(platform=7)
        self.assertEqual(self.run_cli()[0], 1)

    def test_wrong_version(self):
        self.write_ipa(version="48.2.0")
        self.assertIn("does not match --expect-version", self.run_cli()[1])

    def test_duplicate_injection(self):
        self.write_ipa(duplicate=True)
        self.assertIn("already contains BlockTok", self.run_cli()[1])

    def test_encrypted_ipa(self):
        self.write_ipa(encrypted=True)
        self.assertIn("reports encryption", self.run_cli()[1])

    def test_truncated_macho(self):
        with self.assertRaisesRegex(ValueError, "Truncated"):
            preflight.macho(io.BytesIO(b"\xcf\xfa\xed\xfe"))


if __name__ == "__main__":
    unittest.main()

