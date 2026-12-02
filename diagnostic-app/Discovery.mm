// SPDX-License-Identifier: Apache-2.0
#import "Discovery.h"
#import <arpa/inet.h>
#include "raop_mdns.h"

@implementation LAReceiver
@end

static NSString *TXT(NSDictionary *txt, NSString *key) {
    NSData *data = txt[key];
    return data.length ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"";
}

static NSString *ServiceKey(NSNetService *service) {
    return [NSString stringWithFormat:@"%@/%@/%@", service.domain, service.type, service.name];
}

static NSString *Address(NSNetService *service) {
    for (NSData *address in service.addresses) {
        if (address.length < sizeof(struct sockaddr_in)) continue;
        struct sockaddr_in v4;
        [address getBytes:&v4 length:sizeof(v4)];
        if (v4.sin_family != AF_INET || v4.sin_addr.s_addr == INADDR_ANY) continue;
        char text[INET_ADDRSTRLEN];
        if (inet_ntop(AF_INET, &v4.sin_addr, text, sizeof(text)))
            return [NSString stringWithUTF8String:text];
    }
    return nil;
}

@implementation LADiscovery {
    NSArray *_browsers;
    NSMutableDictionary *_services;
    NSMutableSet *_resolved;
    Class _serviceClass;
}

- (void)start {
    [self stop];
    // iOS 6 can register these classes in a different image than the SDK's
    // CFNetwork text stubs. Resolve them after Foundation has been loaded.
    _serviceClass = NSClassFromString(@"NSNetService");
    Class browserClass = NSClassFromString(@"NSNetServiceBrowser");
    if (!_serviceClass || !browserClass) {
        if (self.failed) self.failed();
        return;
    }
    _services = [NSMutableDictionary new];
    _resolved = [NSMutableSet new];
    NSNetServiceBrowser *airplay = [browserClass new];
    NSNetServiceBrowser *raop = [browserClass new];
    _browsers = @[airplay, raop];
    airplay.delegate = self;
    raop.delegate = self;
    [airplay searchForServicesOfType:@"_airplay._tcp." inDomain:@"local."];
    [raop searchForServicesOfType:@"_raop._tcp." inDomain:@"local."];
}

- (void)stop {
    for (NSNetServiceBrowser *browser in _browsers) {
        browser.delegate = nil;
        [browser stop];
    }
    for (NSNetService *service in _services.allValues) {
        service.delegate = nil;
        [service stopMonitoring];
        [service stop];
    }
    _browsers = nil;
    _services = nil;
    _resolved = nil;
}

- (void)publish {
    NSMutableDictionary *catalog = [NSMutableDictionary new];
    NSMutableDictionary *raopServices = [NSMutableDictionary new];
    for (NSString *key in _resolved) {
        NSNetService *service = _services[key];
        if (![service.type hasPrefix:@"_raop."]) continue;
        NSRange separator = [service.name rangeOfString:@"@"];
        if (separator.location == NSNotFound) continue;
        raopServices[[[service.name substringToIndex:separator.location] lowercaseString]] = service;
    }
    for (NSString *key in _resolved) {
        NSNetService *service = _services[key];
        if (![service.type hasPrefix:@"_airplay."]) continue;
        NSDictionary *txt = [_serviceClass dictionaryFromTXTRecordData:service.TXTRecordData ?: [NSData data]];
        NSString *identifier = [[TXT(txt, @"deviceid") stringByReplacingOccurrencesOfString:@":" withString:@""] lowercaseString];
        NSNetService *raop = raopServices[identifier];
        NSDictionary *rtxt = [_serviceClass dictionaryFromTXTRecordData:raop.TXTRecordData ?: [NSData data]];
        NSString *model = TXT(txt, @"model");
        NSString *flags = TXT(txt, @"flags");
        if (!flags.length) flags = TXT(rtxt, @"sf");
        fxchain::RaopReceiver advertised;
        advertised.model = model.UTF8String ?: "";
        advertised.features = fxchain::raopParseFeatures(TXT(txt, @"features").UTF8String ?: "");
        advertised.statusFlags = fxchain::raopParseHexFlags(flags.UTF8String ?: "");
        advertised.passwordRequired = [TXT(rtxt, @"pw") caseInsensitiveCompare:@"true"] == NSOrderedSame;
        fxchain::raopClassifyReceiver(advertised);
        if (!advertised.airplay2) continue;

        LAReceiver *item = [LAReceiver new];
        item.name = service.name;
        item.key = identifier.length ? identifier : key;
        item.model = model;
        item.version = TXT(txt, @"srcvers");
        NSString *raopAddress = Address(raop);
        item.address = raopAddress ?: Address(service);
        item.port = raopAddress ? raop.port : service.port;
        item.pin = advertised.auth == fxchain::RaopDeviceInfo::Auth::HapPin;
        if (advertised.auth == fxchain::RaopDeviceInfo::Auth::Password)
            item.availability = @"Mot de passe de l’enceinte non pris en charge";
        else if (!item.address || item.port <= 0 || item.port > UINT16_MAX)
            item.availability = @"Adresse IPv4 indisponible";
        LAReceiver *previous = catalog[item.key];
        if (!previous || previous.availability) catalog[item.key] = item;
    }
    NSArray *items = [catalog.allValues sortedArrayUsingComparator:^NSComparisonResult(LAReceiver *lhs, LAReceiver *rhs) {
        return [lhs.name localizedCaseInsensitiveCompare:rhs.name];
    }];
    if (self.updated) self.updated(items);
}

- (void)netServiceBrowser:(NSNetServiceBrowser *)browser didFindService:(NSNetService *)service moreComing:(BOOL)more {
    NSString *key = ServiceKey(service);
    if (_services[key] || _services.count >= 64) return;
    _services[key] = service;
    service.delegate = self;
    [service resolveWithTimeout:5];
}

- (void)netServiceBrowser:(NSNetServiceBrowser *)browser didRemoveService:(NSNetService *)service moreComing:(BOOL)more {
    NSString *key = ServiceKey(service);
    NSNetService *previous = _services[key];
    previous.delegate = nil;
    [previous stopMonitoring];
    [previous stop];
    [_services removeObjectForKey:key];
    [_resolved removeObject:key];
    if (!more) [self publish];
}

- (void)netServiceBrowser:(NSNetServiceBrowser *)browser didNotSearch:(NSDictionary *)error {
    if (_browsers.count && browser == _browsers[0] && self.failed) self.failed();
}

- (void)netServiceDidResolveAddress:(NSNetService *)service {
    NSString *key = ServiceKey(service);
    if (_services[key] != service) return;
    [_resolved addObject:key];
    [service startMonitoring];
    [self publish];
}

- (void)netService:(NSNetService *)service didNotResolve:(NSDictionary *)error {
    NSString *key = ServiceKey(service);
    if (_services[key] != service) return;
    service.delegate = nil;
    [_services removeObjectForKey:key];
}

- (void)netService:(NSNetService *)service didUpdateTXTRecordData:(NSData *)data {
    if (_services[ServiceKey(service)] == service) [self publish];
}
@end
