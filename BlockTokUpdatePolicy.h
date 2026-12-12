#import <Foundation/Foundation.h>
#import <CommonCrypto/CommonDigest.h>
#import "BlockTokSessionPolicy.h"

static NSString *const QBUpdateEndpoint=@"https://api.github.com/repos/itschase/BlockTok/releases/latest";
static NSString *const QBGitHubPreviewEndpoint=@"https://api.github.com/repos/itschase/BlockTok/releases?per_page=10";
static NSString *const QBPreviewEndpoint=@"https://apps.itschase.workers.dev/api/blocktok/v1/update/preview";
static NSString *const QBUpdateReleaseRoot=@"https://github.com/itschase/BlockTok/releases";
static NSString *const QBUpdateBinary=@"BlockTok.dylib";
static NSString *const QBUpdateChecksum=@"SHA256.txt";
enum { QBUpdateMetadataLimit=128*1024, QBUpdateBinaryLimit=8*1024*1024, QBUpdateChecksumLimit=256 };

static NSArray<NSNumber *> *QBUpdateVersion(id value) {
    if(![value isKindOfClass:NSString.class]||[value length]>26)return nil;
    NSArray<NSString *> *parts=[value componentsSeparatedByString:@"."];
    if(parts.count!=3)return nil;
    NSMutableArray *version=[NSMutableArray arrayWithCapacity:3];
    NSCharacterSet *nonDigits=[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    for(NSString *part in parts){
        if(!part.length||part.length>8||(part.length>1&&[part hasPrefix:@"0"])||
           [part rangeOfCharacterFromSet:nonDigits].location!=NSNotFound)return nil;
        [version addObject:@(part.intValue)];
    }
    return version;
}

// nil means invalid metadata, an empty result means no newer release in this channel.
static NSDictionary *QBUpdateCandidateForBuild(id json, NSString *installed, NSUInteger installedBuild) {
    BOOL preview=installedBuild>0;
    if(preview){
        if(![json isKindOfClass:NSDictionary.class])return nil;
        json=json[@"preview"];
        if(json==NSNull.null)return @{};
    }
    if(![json isKindOfClass:NSDictionary.class])return nil;
    for(NSString *key in @[@"draft",@"prerelease"]){
        id flag=json[key];
        if(![flag isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)flag)!=CFBooleanGetTypeID())return nil;
        if([flag boolValue]!= (preview&&[key isEqual:@"prerelease"]))return @{};
    }
    NSString *tag=[json[@"tag_name"] isKindOfClass:NSString.class]?json[@"tag_name"]:nil;
    if(![tag hasPrefix:@"v"]||tag.length>(preview?44:27))return nil;
    NSString *version=[tag substringFromIndex:1];
    NSString *hash=nil;
    NSUInteger build=0;
    if(preview){
        NSArray *pieces=[version componentsSeparatedByString:@"-preview."];
        if(pieces.count!=2)return nil;
        id number=json[@"preview_build"];
        if(![number isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)number)==CFBooleanGetTypeID()||
           [number doubleValue]<1||[number doubleValue]>99999999||
           [number doubleValue]!=(double)[number unsignedIntegerValue])return nil;
        build=[number unsignedIntegerValue];
        if(![pieces[1] isEqual:[NSString stringWithFormat:@"%lu",(unsigned long)build]])return nil;
        version=pieces[0];
        hash=[json[@"sha256"] isKindOfClass:NSString.class]?json[@"sha256"]:nil;
        if(hash.length!=64||[hash rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdef"] invertedSet]].location!=NSNotFound)return nil;
    }
    NSArray<NSNumber *> *candidate=QBUpdateVersion(version), *current=QBUpdateVersion(installed);
    if(!current)return nil;
    if(!candidate)return !preview&&[version containsString:@"-"]?@{}:nil;
    NSString *page=[QBUpdateReleaseRoot stringByAppendingFormat:@"/tag/%@",tag];
    if(![page isEqual:json[@"html_url"]])return nil;
    NSComparisonResult order=NSOrderedSame;
    for(NSUInteger i=0;i<3&&order==NSOrderedSame;i++)order=[candidate[i] compare:current[i]];
    if(order==NSOrderedAscending||(!preview&&order==NSOrderedSame)||(preview&&order==NSOrderedSame&&build<=installedBuild))return @{};

    if(![json[@"assets"] isKindOfClass:NSArray.class])return nil;
    NSMutableDictionary *result=[@{@"version":version,@"page":page} mutableCopy];
    if(preview){result[@"version"]=[NSString stringWithFormat:@"%@-preview.%lu",version,(unsigned long)build];result[@"sha256"]=hash;}
    for(id asset in json[@"assets"]){
        if(![asset isKindOfClass:NSDictionary.class])return nil;
        NSString *name=asset[@"name"];
        BOOL binary=[QBUpdateBinary isEqual:name];
        if(!binary&&![QBUpdateChecksum isEqual:name])continue;
        NSString *url=[QBUpdateReleaseRoot stringByAppendingFormat:@"/download/%@/%@",tag,name];
        id size=asset[@"size"];
        if(result[name]||![url isEqual:asset[@"browser_download_url"]]||![@"uploaded" isEqual:asset[@"state"]]||
           ![size isKindOfClass:NSNumber.class]||[size doubleValue]!=(double)[size unsignedIntegerValue]||
           [size unsignedIntegerValue]<1||[size unsignedIntegerValue]>(binary?QBUpdateBinaryLimit:QBUpdateChecksumLimit))return nil;
        result[name]=@{@"url":url,@"size":size};
    }
    return result[QBUpdateBinary]&&result[QBUpdateChecksum]?[result copy]:nil;
}

static inline NSDictionary *QBPreviewCandidateFromGitHub(id json, NSString *installed, NSUInteger installedBuild) {
    if(![json isKindOfClass:NSArray.class]||[json count]>10||!installedBuild)return nil;
    NSDictionary *best=@{};
    NSString *bestVersion=nil;
    for(id item in json){
        if(![item isKindOfClass:NSDictionary.class])continue;
        NSString *tag=[item[@"tag_name"] isKindOfClass:NSString.class]?item[@"tag_name"]:nil;
        if(![tag hasPrefix:@"v"]||tag.length>44)continue;
        NSArray *pieces=[[tag substringFromIndex:1] componentsSeparatedByString:@"-preview."];
        if(pieces.count!=2||!QBUpdateVersion(pieces[0]))continue;
        NSString *build=pieces[1];
        if(!build.length||build.length>8||[build rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location!=NSNotFound)continue;
        NSInteger number=build.integerValue;
        if(number<1||![[NSString stringWithFormat:@"%ld",(long)number] isEqual:build])continue;
        NSArray *assets=[item[@"assets"] isKindOfClass:NSArray.class]?item[@"assets"]:nil;
        NSString *hash=nil;
        for(id asset in assets){
            if(![asset isKindOfClass:NSDictionary.class]||![QBUpdateBinary isEqual:asset[@"name"]])continue;
            NSString *digest=[asset[@"digest"] isKindOfClass:NSString.class]?asset[@"digest"]:nil;
            if([digest hasPrefix:@"sha256:"])hash=[digest substringFromIndex:7];
        }
        if(!hash)continue;
        NSMutableDictionary *entry=[item mutableCopy];
        entry[@"preview_build"]=@(number);entry[@"sha256"]=hash;
        NSDictionary *candidate=QBUpdateCandidateForBuild(@{@"preview":entry},installed,installedBuild);
        if(!candidate.count)continue;
        NSString *version=[NSString stringWithFormat:@"%@-preview.%@",pieces[0],build];
        if(!bestVersion||[version compare:bestVersion options:NSNumericSearch]==NSOrderedDescending){best=candidate;bestVersion=version;}
    }
    return best;
}

static inline NSDictionary *QBUpdateCandidate(id json, NSString *installed) {
    return QBUpdateCandidateForBuild(json,installed,0);
}

// Accept only an exact response for this version/build. Missing, numeric or
// string-valued consent is not permission, and update metadata is independent.
static inline BOOL QBPolicyMatchesBuild(id json, NSString *version, NSUInteger preview) {
    if(![json isKindOfClass:NSDictionary.class])return NO;
    id schema=json[@"schema"], build=json[@"preview"];
    return [schema isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)schema)!=CFBooleanGetTypeID()&&
        [schema doubleValue]==1&&[json[@"version"] isEqual:version]&&[build isKindOfClass:NSNumber.class]&&
        CFGetTypeID((__bridge CFTypeRef)build)!=CFBooleanGetTypeID()&&[build doubleValue]==(double)preview;
}

static inline QBSessionGrantResult QBPolicyCollectionResult(id json, NSString *version, NSUInteger preview) {
    if(!QBPolicyMatchesBuild(json,version,preview))return QBSessionGrantUnavailable;
    id enabled=json[@"collectLogs"];
    if(![enabled isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)enabled)!=CFBooleanGetTypeID())
        return QBSessionGrantUnavailable;
    return [enabled boolValue]?QBSessionGrantConfirmed:QBSessionGrantDenied;
}

static inline BOOL QBPolicyAllowsCollection(id json, NSString *version, NSUInteger preview) {
    return QBPolicyCollectionResult(json,version,preview)==QBSessionGrantConfirmed;
}

static inline BOOL QBAutomaticDiagnosticsAllowed(BOOL deep,BOOL optedIn,double grantUntil,double now) {
    return QBSessionGrantAllows(deep,optedIn,grantUntil,now);
}

static inline BOOL QBUpdateNoticeEligible(BOOL optedIn, NSString *candidate, NSString *lastShown) {
    return optedIn&&candidate.length>0&&![candidate isEqualToString:lastShown];
}

static __attribute__((unused)) BOOL QBUpdateChecksumMatches(NSData *binary, NSData *manifest) {
    if(!binary.length||binary.length>QBUpdateBinaryLimit||!manifest.length||manifest.length>QBUpdateChecksumLimit)return NO;
    NSString *line=[[NSString alloc] initWithData:manifest encoding:NSASCIIStringEncoding];
    NSRegularExpression *format=[NSRegularExpression regularExpressionWithPattern:
        @"\\A([a-fA-F0-9]{64}) [ *]BlockTok\\.dylib(?:\\r?\\n)?\\z" options:0 error:NULL];
    NSTextCheckingResult *match=[format firstMatchInString:line?:@"" options:0 range:NSMakeRange(0,line.length)];
    if(!match)return NO;
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(binary.bytes,(CC_LONG)binary.length,digest);
    NSMutableString *actual=[NSMutableString stringWithCapacity:64];
    for(NSUInteger i=0;i<sizeof(digest);i++)[actual appendFormat:@"%02x",digest[i]];
    return [actual isEqualToString:[line substringWithRange:[match rangeAtIndex:1]].lowercaseString];
}

static BOOL QBUpdateRedirectAllowed(NSURL *source, NSURL *destination, NSUInteger redirects) {
    return redirects==0&&[source.host isEqual:@"github.com"]&&
        [source.path hasPrefix:@"/itschase/BlockTok/releases/download/"]&&
        [destination.scheme isEqual:@"https"]&&[destination.host isEqual:@"release-assets.githubusercontent.com"]&&
        !destination.user&&!destination.password&&!destination.port&&!destination.fragment&&
        [destination.path hasPrefix:@"/github-production-release-asset/"];
}
