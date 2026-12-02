// SPDX-License-Identifier: Apache-2.0
#import <Foundation/Foundation.h>
@class LAReceiver;

@interface LAPlayer : NSObject
@property(nonatomic, readonly) BOOL running;
@property(nonatomic, copy) void (^statusChanged)(NSString *status);
@property(nonatomic, copy) void (^pinRequired)(NSString *receiver);
@property(nonatomic, copy) void (^finished)(NSString *status);
- (void)play:(NSURL *)file onReceiver:(LAReceiver *)receiver;
- (void)playLiveOnReceiver:(LAReceiver *)receiver;
- (void)setLiveVolume:(float)volume;
- (void)submitPIN:(NSString *)pin;
- (void)stop;
- (BOOL)forgetReceivers;
@end
