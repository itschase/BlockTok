#import <Foundation/Foundation.h>
#import <CommonCrypto/CommonDigest.h>

static NSString *const QBUpdateEndpoint=@"https://api.github.com/repos/itschase/BlockTok/releases/latest";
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

// nil means invalid metadata, an empty result means no newer stable release.
static NSDictionary *QBUpdateCandidate(id json, NSString *installed) {
    if(![json isKindOfClass:NSDictionary.class])return nil;
    for(NSString *key in @[@"draft",@"prerelease"]){
        id flag=json[key];
        if(![flag isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)flag)!=CFBooleanGetTypeID())return nil;
        if([flag boolValue])return @{};
    }
    NSString *tag=[json[@"tag_name"] isKindOfClass:NSString.class]?json[@"tag_name"]:nil;
    if(![tag hasPrefix:@"v"]||tag.length>27)return nil;
    NSString *version=[tag substringFromIndex:1];
    NSArray<NSNumber *> *candidate=QBUpdateVersion(version), *current=QBUpdateVersion(installed);
    if(!current)return nil;
    if(!candidate)return [version containsString:@"-"]?@{}:nil;
    NSString *page=[QBUpdateReleaseRoot stringByAppendingFormat:@"/tag/%@",tag];
    if(![page isEqual:json[@"html_url"]])return nil;
    NSComparisonResult order=NSOrderedSame;
    for(NSUInteger i=0;i<3&&order==NSOrderedSame;i++)order=[candidate[i] compare:current[i]];
    if(order!=NSOrderedDescending)return @{};

    if(![json[@"assets"] isKindOfClass:NSArray.class])return nil;
    NSMutableDictionary *result=[@{@"version":version,@"page":page} mutableCopy];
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

static BOOL QBUpdateChecksumMatches(NSData *binary, NSData *manifest) {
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
