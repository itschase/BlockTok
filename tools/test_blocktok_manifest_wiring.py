"""Portable wiring checks; Objective-C executable checks run on the Apple SDK."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
read = lambda p: (ROOT / p).read_text(encoding="utf-8")

class TestManifestWiring(unittest.TestCase):
    def test_callback_gate_and_capture(self):
        source = read("BlockTok.m")
        prepare = source.index("NSDictionary *manifestRecord=nil;")
        send = source.index("BOOL started=QBSubmitBlock", prepare)
        reject = source.index("if(!success)", send)
        committed = source.index("QBManifestEnqueue(provedManifestRecord);", reject)
        self.assertLess(prepare, send)
        self.assertLess(reject, committed)
        self.assertNotIn("QBDeepDiagnostics", source[prepare:send].split("QBTraceAction")[0])
        self.assertIn("if(accepted)QBManifestEnqueue(manifestRecord);", source)

    def test_privacy_policy_and_receipt_order(self):
        header = read("BlockTokManifest.h")
        self.assertIn("#define BLOCKTOK_MANIFEST_ENABLED 0", header)
        self.assertIn("SecKeyVerifySignature", header)
        self.assertIn("completion(nil);", header)
        self.assertIn("config.HTTPShouldSetCookies=NO", header)
        for forbidden in ('@"reporter"', '@"user_id"', '@"sec_user_id"', 'QBDeepDiagnostics('):
            self.assertNotIn(forbidden, header)
        outbound = header[header.index("delegate.finish="):]
        self.assertLess(outbound.index("QBManifestReceiptMatches"), outbound.index('acked[@"acked"]=@YES'))
        self.assertLess(outbound.index("QBManifestSave(acked,url)"), outbound.index("QBManifestRemoveAcked"))
        self.assertIn('if(matches)QBManifestAcceptPolicy(json[@"manifestPolicy"]);', read("BlockTokUpdates.h"))

if __name__ == "__main__":
    unittest.main()
