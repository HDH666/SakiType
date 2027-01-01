#pragma once
#import <Foundation/Foundation.h>

BOOL SakiVerifyBundle(NSURL *app, NSString *version, NSString *pin);
NSURL *SakiStageUpdate(NSURL *image, NSString *digest, NSString *version, NSURL *installed, NSString *pin);
BOOL SakiSwapUpdate(NSURL *installed, NSURL *candidate, NSString *version, NSString *pin,
                    BOOL (^launch)(NSURL *));
