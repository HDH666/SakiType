#import <AppKit/AppKit.h>
#import "voice_config.h"
#import <QuartzCore/QuartzCore.h>
#import "hex_host.h"

static NSUserDefaults *prefs;


static NSString *tr(NSString *zh, NSString *en) {
    NSInteger lang = [prefs integerForKey:@"language"];
    if (!lang) {
        NSString *s = NSLocale.preferredLanguages.firstObject;
        lang = [s hasPrefix:@"zh"] ? ([s containsString:@"Hant"] || [s containsString:@"TW"] ||
               [s containsString:@"HK"] || [s containsString:@"MO"] ? 2 : 1) : 3;
    }
    if (lang == 3) return en;
    if (lang == 1) return zh;
    NSMutableString *converted = zh.mutableCopy;
    CFStringTransform((__bridge CFMutableStringRef)converted, NULL, CFSTR("Hans-Hant"), false);
    return converted;
}

#import "output_regex.h"

static NSString *formatOutput(NSString *text) {
    if ([prefs boolForKey:@"spacing"]) {
        for (NSString *pattern in @[@"(\\p{Han})([A-Za-z0-9])", @"([A-Za-z0-9])(\\p{Han})"]) {
            NSRegularExpression *r = [NSRegularExpression regularExpressionWithPattern:pattern options:0 error:nil];
            text = [r stringByReplacingMatchesInString:text options:0 range:NSMakeRange(0,text.length) withTemplate:@"$1 $2"];
        }
    }
    text=[text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSDictionary *rule=outputRule();
    if (!text.length || ![rule[@"enabled"] boolValue]) return text;
    return replaceOutput(text,rule[@"pattern"],rule[@"replacement"]) ?: text;
}
