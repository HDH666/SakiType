#pragma once
#import <Foundation/Foundation.h>

static NSString *const defaultPattern = @"。$";

static inline NSDictionary *outputRule(NSUserDefaults *prefs) {
    return [prefs dictionaryForKey:@"outputRegex"] ?:
        @{@"enabled":@YES, @"pattern":defaultPattern, @"replacement":@""};
}

// Keep expensive user patterns from holding up dictation or a live preview.
// Return nil on failure so the caller can retain the unmodified transcript.
static inline NSString *replaceOutput(NSString *text, NSString *pattern, NSString *replacement) {
    if (!pattern.length || !replacement) return nil;
    NSRegularExpression *regex=[NSRegularExpression regularExpressionWithPattern:pattern options:0 error:NULL];
    if (!regex) return nil;
    NSMutableString *result=[NSMutableString string];
    __block NSUInteger start=0;
    __block BOOL aborted=NO;
    double deadline=NSProcessInfo.processInfo.systemUptime+0.05;
    [regex enumerateMatchesInString:text options:NSMatchingReportProgress range:NSMakeRange(0,text.length)
        usingBlock:^(NSTextCheckingResult *match, NSMatchingFlags flags, BOOL *stop) {
            if ((flags & NSMatchingInternalError) || NSProcessInfo.processInfo.systemUptime>deadline ||
                result.length>1024*1024) {
                aborted=YES;
                *stop=YES;
                return;
            }
            if (!match) return;
            [result appendString:[text substringWithRange:NSMakeRange(start,match.range.location-start)]];
            [result appendString:[regex replacementStringForResult:match inString:text offset:0 template:replacement]];
            start=NSMaxRange(match.range);
        }];
    if (aborted) return nil;
    [result appendString:[text substringFromIndex:start]];
    return result;
}

// A bare expression deletes matches. In s/pattern/template/ only an
// unescaped slash separates fields. Keep regex and template escapes intact.
static inline NSDictionary *parseOutputRule(NSString *source) {
    if (!source.length) return @{@"enabled":@NO, @"pattern":defaultPattern, @"replacement":@""};
    if (![source hasPrefix:@"s/"])
        return @{@"enabled":@YES, @"pattern":source, @"replacement":@""};
    NSMutableString *field=[NSMutableString string];
    NSString *pattern=nil;
    for (NSUInteger i=2;i<source.length;i++) {
        unichar c=[source characterAtIndex:i];
        if (c=='\\' && i+1<source.length) {
            unichar next=[source characterAtIndex:++i];
            if (next!='/') [field appendString:@"\\"];
            [field appendFormat:@"%C",next];
        } else if (c!='/') {
            [field appendFormat:@"%C",c];
        } else if (!pattern) {
            if (!field.length) return nil;
            pattern=field.copy;
            [field setString:@""];
        } else {
            if (i+1!=source.length) return nil;
            return @{@"enabled":@YES, @"pattern":pattern, @"replacement":field.copy};
        }
    }
    return nil;
}

static inline NSString *outputRuleSource(NSDictionary *rule) {
    if (![rule[@"enabled"] boolValue]) return @"";
    NSString *pattern=rule[@"pattern"], *replacement=rule[@"replacement"];
    if (!replacement.length && ![pattern hasPrefix:@"s/"]) return pattern;
    return [NSString stringWithFormat:@"s/%@/%@/",
        [pattern stringByReplacingOccurrencesOfString:@"/" withString:@"\\/"],
        [replacement stringByReplacingOccurrencesOfString:@"/" withString:@"\\/"]];
}
