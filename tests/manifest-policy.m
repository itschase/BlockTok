#import <Foundation/Foundation.h>
#include <assert.h>
#define BLOCKTOK_VERSION "1.3.4"
#define QB_MANIFEST_UNIT_TEST 1
#import "../BlockTokManifest.h"

static NSDictionary *sign(SecKeyRef key, NSDictionary *fields) {
    NSData *payload=[NSJSONSerialization dataWithJSONObject:fields options:NSJSONWritingSortedKeys error:NULL];
    NSMutableData *message=[[QBManifestContext dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];
    [message appendData:payload];
    NSData *signature=CFBridgingRelease(SecKeyCreateSignature(key,kSecKeyAlgorithmECDSASignatureMessageX962SHA256,
        (__bridge CFDataRef)message,NULL));
    assert(signature.length);
    return @{@"payload":[payload base64EncodedStringWithOptions:0],@"signature":[signature base64EncodedStringWithOptions:0]};
}

int main(void) {
    @autoreleasepool {
        NSDate *date=[NSDate dateWithTimeIntervalSince1970:1796131200];
        NSDictionary *record=QBManifestRecord(@"@Creator_12",YES,NO,YES,date);
        assert([record[@"username"] isEqual:@"creator_12"]&&[record[@"source"] isEqual:@"auto"]);
        assert(record.count==5 && !record[@"user_id"] && !record[@"reporter"]);
        assert(!QBManifestRecord(@"hi;there",YES,NO,YES,date) && !QBManifestRecord(@"creator",YES,YES,NO,date));
        assert(!QBManifestRecord(@"creator",NO,NO,NO,date));
        assert([QBManifestRecord(@"creator",NO,YES,NO,date)[@"source"] isEqual:@"manual"]);
        NSString *uuid=@"01234567-89ab-4def-8123-0123456789ab";
        NSData *wire=QBManifestWire(@[record],uuid);
        assert(wire.length&&[wire isEqual:QBManifestWire(@[record],uuid)]);
        NSDictionary *packet=[NSJSONSerialization JSONObjectWithData:wire options:0 error:NULL];
        assert([packet[@"batchId"] isEqual:uuid]&&[packet[@"part"] isEqual:@1]&&[packet[@"parts"] isEqual:@1]);
        assert([packet[@"records"] isEqual:@[record]]&&!QBManifestWire(@[],uuid)&&!QBManifestWire(@[record],@"bad"));
        assert(!QBManifestLaunchEligible(10,54.99,YES,NO));
        assert(QBManifestLaunchEligible(10,55,YES,NO));
        assert(!QBManifestLaunchEligible(10,80,NO,NO));
        assert(!QBManifestLaunchEligible(10,80,YES,YES));
        NSString *digest=QBManifestSHA256([@"abc" dataUsingEncoding:NSUTF8StringEncoding]);
        assert([digest isEqual:@"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"]);
        NSDictionary *receipt=@{@"stored":@YES,@"batchId":@"batch",@"part":@1,@"digest":digest};
        assert(QBManifestReceiptMatches(receipt,201,@"batch",digest));
        assert(QBManifestReceiptMatches(receipt,200,@"batch",digest));
        assert(!QBManifestReceiptMatches(receipt,409,@"batch",digest));
        assert(!QBManifestReceiptMatches(receipt,201,@"batch",@"wrong"));
        assert(!QBManifestReceiptMatches(receipt,201,@"other",digest));

        NSDictionary *attrs=@{(__bridge id)kSecAttrKeyType:(__bridge id)kSecAttrKeyTypeECSECPrimeRandom,
            (__bridge id)kSecAttrKeySizeInBits:@256};
        SecKeyRef privateKey=SecKeyCreateRandomKey((__bridge CFDictionaryRef)attrs,NULL);
        assert(privateKey);
        SecKeyRef publicKey=SecKeyCopyPublicKey(privateKey);
        NSData *pin=CFBridgingRelease(SecKeyCopyExternalRepresentation(publicKey,NULL));
        assert(pin.length==65);
        NSMutableDictionary *policy=[@{@"version":@"1.3.4",@"preview":@0,@"schemaVersion":@1,@"policyVersion":@1,
            @"issuedAt":@100,@"expiresAt":@500,@"enabled":@YES,@"receiver":QBManifestReceiver,@"capability":@"test-only"} mutableCopy];
        NSDictionary *signedPolicy=sign(privateKey,policy);
        assert(QBManifestValidateSignedPolicy(signedPolicy,pin,@"1.3.4",0,200));
        assert(!QBManifestValidateSignedPolicy(signedPolicy,pin,@"1.3.4",1,200));
        assert(!QBManifestValidateSignedPolicy(signedPolicy,pin,@"1.3.4",0,500));
        NSMutableDictionary *tampered=[signedPolicy mutableCopy];tampered[@"signature"]=@"YQ==";
        assert(!QBManifestValidateSignedPolicy(tampered,pin,@"1.3.4",0,200));
        policy[@"receiver"]=@"https://example.invalid/parts";
        assert(!QBManifestValidateSignedPolicy(sign(privateKey,policy),pin,@"1.3.4",0,200));
        policy[@"receiver"]=QBManifestReceiver;policy[@"enabled"]=@NO;
        NSDictionary *disabled=QBManifestValidateSignedPolicy(sign(privateKey,policy),pin,@"1.3.4",0,200);
        assert(disabled && !disabled.count);
        NSArray<NSString *> *args=NSProcessInfo.processInfo.arguments;
        assert(args.count==2);
        NSData *fixture=[NSData dataWithContentsOfFile:args[1]];
        NSDictionary *vector=[NSJSONSerialization JSONObjectWithData:fixture options:0 error:NULL];
        NSData *workerPin=[[NSData alloc] initWithBase64EncodedString:vector[@"publicKey"] options:0];
        NSDictionary *workerPolicy=QBManifestValidateSignedPolicy(vector[@"policy"],workerPin,@"1.3.4",0,
            [vector[@"now"] doubleValue]);
        assert([workerPolicy[@"receiver"] isEqual:QBManifestReceiver]&&[workerPolicy[@"capability"] length]);
        assert(!QBManifestValidateSignedPolicy(vector[@"policy"],workerPin,@"1.3.4",0,
            [vector[@"now"] doubleValue]+900));
        CFRelease(publicKey);CFRelease(privateKey);
    }
}
