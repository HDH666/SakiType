// Isolated metadata and menu tests. Do not request a real release in the offline suite.
#import "../libs/host/mac/update.m"
#include <assert.h>

void testUpdateMenu(CloudController *owner) {
    NSString *url=@"https://github.com/HDH666/SakiType/releases/download/v0.2.0/SakiType-0.2.0-arm64.dmg";
    NSMutableDictionary *item=[@{@"name":@"SakiType-0.2.0-arm64.dmg",@"browser_download_url":url,
        @"size":@1234,@"digest":[@"sha256:" stringByPaddingToLength:71 withString:@"a" startingAtIndex:0]} mutableCopy];
    NSMutableDictionary *record=[@{@"tag_name":@"v0.2.0",@"draft":@NO,@"prerelease":@NO,@"assets":@[item]} mutableCopy];
    assert(releaseAsset(record)==item);
    record[@"draft"]=@YES; assert(!releaseAsset(record)); record[@"draft"]=@NO;
    record[@"prerelease"]=@YES; assert(!releaseAsset(record)); record[@"prerelease"]=@NO;
    record[@"tag_name"]=@"v0.2.0-beta"; assert(!releaseAsset(record)); record[@"tag_name"]=@"v0.2.0";
    item[@"browser_download_url"]=@"https://example.org/asset"; assert(!releaseAsset(record));
    item[@"browser_download_url"]=url;
    item[@"size"]=@0; assert(!releaseAsset(record));
    item[@"size"]=@(maxImage+1); assert(!releaseAsset(record));
    item[@"size"]=@1234;
    [item removeObjectForKey:@"digest"]; assert(!releaseAsset(record));
    record[@"assets"]=@[NSNull.null]; assert(!releaseAsset(record));
    assert(!releaseAsset(@{}));
    NSMenu *menu=[NSMenu new];
    [owner addUpdateItem:menu];
    assert(updateItem.target==owner && updateItem.enabled);
    [owner checkUpdate:nil];
    assert(saki_mac_update_requested() && !updateItem.enabled);
    [owner addUpdateItem:menu];
    assert(!updateItem.enabled);
    saki_mac_update_finish(2);
    assert(!saki_mac_update_requested() && updateItem.enabled && phase==Idle);
    phase=Failed;
    saki_mac_update_finish(1);
    assert(phase==Idle && !manual);
}
