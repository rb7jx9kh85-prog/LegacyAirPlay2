// SPDX-License-Identifier: Apache-2.0
#import <Foundation/Foundation.h>

@interface LAReceiver : NSObject
@property(nonatomic, copy) NSString *name;
@property(nonatomic, copy) NSString *key;
@property(nonatomic, copy) NSString *address;
@property(nonatomic, copy) NSString *model;
@property(nonatomic, copy) NSString *version;
@property(nonatomic, copy) NSString *availability;
@property(nonatomic) BOOL pin;
@property(nonatomic) NSInteger port;
@end

@interface LADiscovery : NSObject <NSNetServiceBrowserDelegate, NSNetServiceDelegate>
@property(nonatomic, copy) void (^updated)(NSArray *receivers);
@property(nonatomic, copy) void (^failed)(void);
- (void)start;
- (void)stop;
@end
