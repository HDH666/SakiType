// Thin native adapters. No protocol messages, configuration, or session policy.
#import <Foundation/Foundation.h>
#import <CommonCrypto/CommonCryptor.h>
#import <Security/Security.h>
#define OPENSSL_API_COMPAT 0x10101000L
#import <openssl/ec.h>
#import <openssl/obj_mac.h>
#import <opus/opus.h>

uint64_t cloud_random(uint8_t *out, size_t n) {
    return SecRandomCopyBytes(kSecRandomDefault,n,out)==errSecSuccess;
}
uint64_t cloud_epoch(void) { return (uint64_t)(NSDate.date.timeIntervalSince1970*1000); }

uint64_t cloud_aes(uint64_t encrypt,const void *key,size_t k,const void *in,size_t n,void *out,size_t cap) {
    size_t done=0;
    CCCryptorStatus rc=CCCrypt(encrypt?kCCEncrypt:kCCDecrypt,kCCAlgorithmAES,
        kCCOptionECBMode|kCCOptionPKCS7Padding,key,k,NULL,in,n,out,cap,&done);
    return rc==kCCSuccess ? done+1 : 0;
}

uint64_t cloud_ec_new(uint8_t *out,size_t n) {
    EC_KEY *key=EC_KEY_new_by_curve_name(NID_secp128r1);
    if (!key || n!=33 || EC_KEY_generate_key(key)!=1 ||
        EC_POINT_point2oct(EC_KEY_get0_group(key),EC_KEY_get0_public_key(key),
            POINT_CONVERSION_UNCOMPRESSED,out,n,NULL)!=n) {
        EC_KEY_free(key);
        return 0;
    }
    return (uintptr_t)key;
}
void cloud_ec_free(uint64_t handle) { EC_KEY_free((EC_KEY *)(uintptr_t)handle); }
uint64_t cloud_ec_shared(uint64_t handle,const uint8_t *peer,size_t n,uint8_t *out,size_t cap) {
    EC_KEY *key=(EC_KEY *)(uintptr_t)handle;
    if (!key || n!=33 || peer[0]!=4 || cap!=16) return 0;
    const EC_GROUP *g=EC_KEY_get0_group(key);
    EC_POINT *point=EC_POINT_new(g);
    BOOL ok=point && EC_POINT_oct2point(g,point,peer,n,NULL)==1 &&
        EC_POINT_is_at_infinity(g,point)==0 && EC_POINT_is_on_curve(g,point,NULL)==1 &&
        ECDH_compute_key(out,cap,point,key,NULL)==16;
    EC_POINT_free(point);
    return ok;
}
uint64_t cloud_encoder(void) {
    int error=0;
    OpusEncoder *enc=opus_encoder_create(16000,1,OPUS_APPLICATION_AUDIO,&error);
    if (!enc || error || opus_encoder_ctl(enc,OPUS_SET_BITRATE(64000)) ||
        opus_encoder_ctl(enc,OPUS_SET_COMPLEXITY(10)) || opus_encoder_ctl(enc,OPUS_SET_SIGNAL(OPUS_SIGNAL_VOICE)) ||
        opus_encoder_ctl(enc,OPUS_SET_BANDWIDTH(OPUS_BANDWIDTH_WIDEBAND)) ||
        opus_encoder_ctl(enc,OPUS_SET_VBR(1)) || opus_encoder_ctl(enc,OPUS_SET_VBR_CONSTRAINT(1)) ||
        opus_encoder_ctl(enc,OPUS_SET_DTX(0)) || opus_encoder_ctl(enc,OPUS_SET_INBAND_FEC(0)) ||
        opus_encoder_ctl(enc,OPUS_SET_PACKET_LOSS_PERC(0)) || opus_encoder_ctl(enc,OPUS_SET_LSB_DEPTH(24))) {
        if (enc) opus_encoder_destroy(enc);
        return 0;
    }
    return (uintptr_t)enc;
}
void cloud_encoder_free(uint64_t h) { if (h) opus_encoder_destroy((OpusEncoder *)(uintptr_t)h); }
uint64_t cloud_encode(uint64_t h,const float *input,size_t n,uint8_t *out,size_t cap) {
    if (!h || !n || n>320 || cap<1500) return 0;
    int16_t pcm[320]={0};
    for (size_t i=0;i<n;i++) if (isfinite(input[i]))
        pcm[i]=(int16_t)fminf(32767,fmaxf(-32768,input[i]*32768));
    int len=opus_encode((OpusEncoder *)(uintptr_t)h,pcm,320,out,1500);
    return len>0 ? len : 0;
}

@interface CloudSocket : NSObject <NSURLSessionWebSocketDelegate>
@property NSURLSession *session;
@property NSURLSessionWebSocketTask *task;
@property NSString *protocolName;
@property NSMutableArray<NSData *> *inbox;
@property NSUInteger bytes;
@property NSInteger state;
@property NSMutableArray<NSNumber *> *writes;
@end

@implementation CloudSocket
- (void)readNext {
    __weak CloudSocket *weakSelf=self;
    [self.task receiveMessageWithCompletionHandler:^(NSURLSessionWebSocketMessage *m,NSError *err) {
        CloudSocket *s=weakSelf;
        if (!s) return;
        @synchronized(s) {
            if (s.state!=1) return;
            if (err || m.type!=NSURLSessionWebSocketMessageTypeData || !m.data.length ||
                s.bytes+m.data.length>16777216 || s.inbox.count>=128) {
                s.state=-1;
                return;
            }
            [s.inbox addObject:m.data];
            s.bytes+=m.data.length;
            [s readNext];
        }
    }];
}
- (void)URLSession:(NSURLSession *)session webSocketTask:(NSURLSessionWebSocketTask *)task
    didOpenWithProtocol:(NSString *)protocol {
    @synchronized(self) {
        if (self.state) return;
        self.state=[protocol isEqualToString:self.protocolName] ? 1 : -1;
        if (self.state==1) [self readNext];
    }
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
    didCompleteWithError:(NSError *)error {
    @synchronized(self) { self.state=-1; }
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
    willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
    completionHandler:(void (^)(NSURLRequest *))completionHandler { completionHandler(nil); }
@end

static CloudSocket *socketFor(uint64_t h) { return (__bridge CloudSocket *)(void *)(uintptr_t)h; }
uint64_t cloud_ws_open(const uint8_t *url,size_t len,const uint8_t *proto,size_t n) {
    @autoreleasepool {
        CloudSocket *s=[CloudSocket new];
        NSURL *u=[NSURL URLWithString:[[NSString alloc] initWithBytes:url length:len encoding:NSUTF8StringEncoding]];
        s.protocolName=[[NSString alloc] initWithBytes:proto length:n encoding:NSUTF8StringEncoding];
        if (![u.scheme isEqualToString:@"wss"] || !s.protocolName.length) return 0;
        s.inbox=[NSMutableArray array];
        s.writes=[NSMutableArray array];
        NSURLSessionConfiguration *cfg=NSURLSessionConfiguration.ephemeralSessionConfiguration;
        cfg.URLCache=nil;
        cfg.HTTPCookieStorage=nil;
        cfg.URLCredentialStorage=nil;
        s.session=[NSURLSession sessionWithConfiguration:cfg delegate:s delegateQueue:nil];
        s.task=[s.session webSocketTaskWithURL:u protocols:@[s.protocolName]];
        s.task.maximumMessageSize=8388608;
        [s.task resume];
        return (uintptr_t)CFBridgingRetain(s);
    }
}
// 0 connecting, 1 ready, 2 failed, otherwise next payload size + 2.
uint64_t cloud_ws_state(uint64_t h) {
    CloudSocket *s=socketFor(h);
    @synchronized(s) {
        if (s.inbox.count) return s.inbox.firstObject.length+2;
        if (s.writes.count && NSProcessInfo.processInfo.systemUptime>=s.writes.firstObject.doubleValue) return 2;
        return s.state<0 ? 2 : s.state;
    }
}
uint64_t cloud_ws_read(uint64_t h,uint8_t *out,size_t n) {
    @autoreleasepool {
        CloudSocket *s=socketFor(h);
        @synchronized(s) {
            NSData *data=s.inbox.firstObject;
            if (!data || data.length!=n) return 0;
            [data getBytes:out length:n];
            [s.inbox removeObjectAtIndex:0];
            s.bytes-=n;
            return 1;
        }
    }
}
void cloud_ws_send(uint64_t h,const uint8_t *data,size_t n) {
    @autoreleasepool {
        CloudSocket *s=socketFor(h);
        NSURLSessionWebSocketMessage *m=[[NSURLSessionWebSocketMessage alloc]
            initWithData:[NSData dataWithBytes:data length:n]];
        NSNumber *deadline=@(NSProcessInfo.processInfo.systemUptime+5);
        @synchronized(s) {
            if (s.state!=1 || s.writes.count>=128) { s.state=-1; return; }
            [s.writes addObject:deadline];
        }
        [s.task sendMessage:m completionHandler:^(NSError *err) {
            @synchronized(s) {
                NSUInteger idx=[s.writes indexOfObject:deadline];
                if (idx!=NSNotFound) [s.writes removeObjectAtIndex:idx];
                if (err) s.state=-1;
            }
        }];
    }
}
void cloud_ws_close(uint64_t h) {
    if (!h) return;
    @autoreleasepool {
        CloudSocket *s=CFBridgingRelease((void *)(uintptr_t)h);
        @synchronized(s) { s.state=-1; }
        [s.task cancel];
        [s.session invalidateAndCancel];
    }
}
