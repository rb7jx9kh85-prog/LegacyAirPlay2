// SPDX-License-Identifier: Apache-2.0
#import "Player.h"
#import "Discovery.h"
#import <AudioToolbox/AudioToolbox.h>
#import <Security/Security.h>
#include <array>
#include <atomic>
#include <cmath>
#include "raop_loop.h"
#include "raop_sender.h"
#include "ring_buffer.h"
#include "../core/LivePcm.hpp"
#include "../integrations/spotify6/LAAudioOutput.h"

using namespace fxchain;
using namespace std::chrono;

static const unsigned SampleRate = 44100;
static std::atomic<LivePcm *> ActiveOutput{nullptr};

bool LAOfferOutputPCM(const int16_t *samples, size_t frames, unsigned channels, double rate) {
    LivePcm *output = ActiveOutput.load();
    return output && output->offer(samples, frames, channels, rate);
}
static NSString *const CredentialsService = @"com.alpinia.legacyairplay2.pairing";

static NSMutableDictionary *KeyQuery(NSString *service, NSString *account) {
    NSMutableDictionary *query = [@{(__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: service} mutableCopy];
    if (account) query[(__bridge id)kSecAttrAccount] = account;
    return query;
}

static NSData *ReadKey(NSString *service, NSString *account) {
    NSMutableDictionary *query = KeyQuery(service, account);
    query[(__bridge id)kSecReturnData] = @YES;
    CFTypeRef result = NULL;
    return SecItemCopyMatching((__bridge CFDictionaryRef)query, &result) == errSecSuccess
        ? (__bridge_transfer NSData *)result : nil;
}

static BOOL SaveKey(NSString *service, NSString *account, NSData *data) {
    if (!data) return NO;
    NSMutableDictionary *query = KeyQuery(service, account);
    NSDictionary *newValue = @{(__bridge id)kSecValueData: data};
    OSStatus status = SecItemUpdate((__bridge CFDictionaryRef)query, (__bridge CFDictionaryRef)newValue);
    if (status == errSecItemNotFound) {
        [query addEntriesFromDictionary:newValue];
        query[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
        status = SecItemAdd((__bridge CFDictionaryRef)query, NULL);
    }
    return status == errSecSuccess;
}

static NSString *SenderID() {
    NSString *service = @"com.alpinia.legacyairplay2.identity";
    NSData *stored = ReadKey(service, @"sender");
    if (stored.length == 6) {
        const unsigned char *b = (const unsigned char *)stored.bytes;
        return [NSString stringWithFormat:@"%02X:%02X:%02X:%02X:%02X:%02X",
                b[0], b[1], b[2], b[3], b[4], b[5]];
    }
    unsigned char b[6];
    if (SecRandomCopyBytes(kSecRandomDefault, sizeof(b), b) != 0) return nil;
    b[0] = (b[0] & 0xfc) | 2;
    SaveKey(service, @"sender", [NSData dataWithBytes:b length:sizeof(b)]);
    return [NSString stringWithFormat:@"%02X:%02X:%02X:%02X:%02X:%02X",
            b[0], b[1], b[2], b[3], b[4], b[5]];
}

class PcmSource {
public:
    ~PcmSource() { if (file) ExtAudioFileDispose(file); }
    bool open(NSURL *url) {
        if (!url) return true;
        if (!url.isFileURL || ExtAudioFileOpenURL((__bridge CFURLRef)url, &file)) return false;
        AudioStreamBasicDescription pcm = {};
        pcm.mSampleRate = SampleRate;
        pcm.mFormatID = kAudioFormatLinearPCM;
        pcm.mFormatFlags = kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked;
        pcm.mChannelsPerFrame = 2;
        pcm.mBitsPerChannel = 16;
        pcm.mFramesPerPacket = 1;
        pcm.mBytesPerPacket = pcm.mBytesPerFrame = 4;
        return ExtAudioFileSetProperty(file, kExtAudioFileProperty_ClientDataFormat, sizeof(pcm), &pcm) == noErr;
    }

    OSStatus read(std::array<int16_t, 2048>& buffer, UInt32& count) {
        count = buffer.size() / 2;
        if (file) {
            AudioBufferList io = {1, {{2, count * 4, buffer.data()}}};
            return ExtAudioFileRead(file, &count, &io);
        }
        count = std::min(count, SampleRate * 5 - toneFrame);
        for (UInt32 i = 0; i < count; ++i, ++toneFrame) {
            const double t = double(toneFrame) / SampleRate;
            const double position = t - std::floor(t * 2) / 2;
            const double envelope = std::max(0.0, 1 - std::abs(position - 0.18) / 0.15);
            const int frequency = unsigned(t) % 2 ? 660 : 550;
            const int16_t sample = int16_t(2400 * envelope * std::sin(2 * M_PI * frequency * t));
            buffer[i * 2] = buffer[i * 2 + 1] = sample;
        }
        return noErr;
    }
private:
    ExtAudioFileRef file = nullptr;
    UInt32 toneFrame = 0;
};

@implementation LAPlayer {
    dispatch_queue_t _worker;
    std::atomic<bool> _cancel;
    std::atomic<int> _liveVolume;
    BOOL _live;
    NSString *_pin;
}

- (instancetype)init {
    if ((self = [super init])) {
        _worker = dispatch_queue_create("com.alpinia.legacyairplay2.player", DISPATCH_QUEUE_SERIAL);
        _cancel.store(false);
        _liveVolume.store(-1);
    }
    return self;
}

- (void)postStatus:(NSString *)status {
    dispatch_async(dispatch_get_main_queue(), ^{ if (self.statusChanged) self.statusChanged(status); });
}

- (void)play:(NSURL *)file onReceiver:(LAReceiver *)receiver {
    [self begin:file live:NO receiver:receiver];
}

- (void)playLiveOnReceiver:(LAReceiver *)receiver {
    [self begin:nil live:YES receiver:receiver];
}

- (void)setLiveVolume:(float)volume {
    if (volume >= 0.0f && volume <= 1.0f)
        _liveVolume.store(static_cast<int>(volume * 100.0f + 0.5f));
}

- (void)begin:(NSURL *)file live:(BOOL)live receiver:(LAReceiver *)receiver {
    if (_running || !receiver || receiver.availability) return;
    _live = live;
    @synchronized (self) { _pin = nil; }
    _cancel.store(false);
    _running = YES;
    [self postStatus:[NSString stringWithFormat:@"Connexion à %@…", receiver.name]];
    dispatch_async(_worker, ^{
        @autoreleasepool {
            NSString *result;
            try {
                result = [self runFile:file live:live receiver:receiver];
            } catch (const std::exception&) {
                result = @"Erreur du moteur audio.";
            }
            if (live) {
                LivePcm *output = ActiveOutput.exchange(nullptr);
                if (output) output->stop();
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                self->_running = NO;
                self->_live = NO;
                if (self.finished) self.finished(result);
            });
        }
    });
}

- (NSString *)runFile:(NSURL *)file live:(BOOL)live receiver:(LAReceiver *)receiver {
    if (_cancel.load()) return @"Lecture arrêtée.";
    PcmSource source;
    if (!live && !source.open(file)) return @"Le fichier audio est illisible ou protégé.";
    NSString *identity = SenderID();
    if (!identity) return @"Impossible d’initialiser la source aléatoire.";
    NSData *stored = ReadKey(CredentialsService, receiver.key);
    const auto credentials = stored.length
        ? std::string((const char *)stored.bytes, stored.length) : std::string();

    bool streaming = false;
    bool closed = false;
    bool saved = true;
    NSString *error = nil;
    RaopLoop loop;
    RingBuffer<int16_t> ring(16384);
    LivePcm *output = nullptr;
    if (live) {
        // A stable address avoids invalidating the pointer held by AudioQueue.
        // The receiver picker permits only one live session in this process.
        static LivePcm sharedOutput;
        output = &sharedOutput;
        output->reset();
        ActiveOutput.store(output);
    }
    RaopEvents events;
    events.launched = [&](bool ready, const std::string& reason) {
        streaming = ready;
        if (ready) {
            if (output && !_cancel.load()) {
                output->start();
                // Close the gate if stop raced the start.
                if (_cancel.load()) output->stop();
                NSLog(@"[LegacyAirPlay2] Live AirPlay 2 session established");
            } else if (!file && !live) {
                NSLog(@"[LegacyAirPlay2] AirPlay 2 tone session established");
            }
            [self postStatus:[NSString stringWithFormat:@"Envoi AirPlay 2 vers %@…", receiver.name]];
        } else {
            error = [NSString stringWithUTF8String:reason.c_str()] ?: @"Connexion refusée.";
        }
    };
    events.closed = [&] { closed = true; };
    events.pinRequired = [&](const std::string&) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!self->_cancel.load() && self.pinRequired) self.pinRequired(receiver.name);
        });
    };
    events.credentialsObtained = [&](const std::string&, const std::string& json) {
        saved = SaveKey(CredentialsService, receiver.key, [NSData dataWithBytes:json.data() length:json.size()]);
    };

    RaopSender sender(loop, std::move(events));
    sender.attachRing(output ? &output->samples : &ring);
    sender.setInputFormat(SampleRate);
    sender.setStrictReceiverAuth(true);
    sender.setAuth(receiver.pin ? RaopDeviceInfo::Auth::HapPin : RaopDeviceInfo::Auth::HapTransient,
                   true, receiver.key.UTF8String, credentials, {});
    sender.setIdentity({"LegacyAirPlay 2", identity.UTF8String, "iPhone4,1"});
    sender.start(receiver.address.UTF8String, uint16_t(receiver.port), receiver.name.UTF8String);

    int lastVolume = -1;
    const auto volumeInterval = milliseconds(100);
    const auto applyLiveVolume = [&] {
        const int volume = _liveVolume.load();
        if (volume < 0 || volume == lastVolume) return;
        sender.setVolume(volume);
        lastVolume = volume;
        if (streaming) NSLog(@"[LegacyAirPlay2] Requested AirPlay volume %d%%", volume);
    };
    // start() resets pending volume. Seed it before processing the handshake,
    // so the first SET_PARAMETER uses the phone level instead of full volume.
    if (live) applyLiveVolume();
    auto nextVolumeUpdate = RaopSender::Clock::now() + volumeInterval;

    std::array<int16_t, 2048> buffer;
    uint64_t frames = 0;
    bool eof = false;
    bool reportedPCM = false;
    const auto never = RaopSender::Clock::time_point::max();
    auto drainUntil = never;
    while (!_cancel.load() && !closed && sender.active()) {
        @autoreleasepool {
            if (sender.waitingForPin()) {
                NSString *entered;
                @synchronized (self) { entered = _pin; _pin = nil; }
                if (entered) sender.submitPin(entered.UTF8String);
            }
            if (output && output->failed() != LivePcm::Failure::None) {
                error = output->failed() == LivePcm::Failure::Format
                    ? @"Format AirPlay non pris en charge. Retour à l’iPhone."
                    : @"Envoi trop lent. Retour à l’iPhone.";
                break;
            }
            if (live) {
                const auto now = RaopSender::Clock::now();
                if (now >= nextVolumeUpdate) {
                    applyLiveVolume();
                    nextVolumeUpdate = now + volumeInterval;
                }
            }
            if (output && !reportedPCM && output->samples.availableRead()) {
                reportedPCM = true;
                NSLog(@"[LegacyAirPlay2] Live audio buffers received");
            }
            if (!live && !eof && ring.availableWrite() >= buffer.size()) {
                UInt32 count = 0;
                if (source.read(buffer, count) != noErr) {
                    error = @"Décodage interrompu. Vérifiez le format du fichier.";
                    break;
                }
                eof = count == 0;
                if (!eof) {
                    ring.tryPush(std::span<const int16_t>(buffer.data(), size_t(count) * 2));
                    frames += count;
                }
            }
            if (eof && streaming && ring.availableRead() == 0 && drainUntil == never)
                drainUntil = RaopSender::Clock::now() + milliseconds(2500);
            if (RaopSender::Clock::now() >= drainUntil) break;
            loop.pump(sender, milliseconds(15));
        }
    }
    if (output) output->stop();
    sender.stop();
    if (_cancel.load()) return @"Lecture arrêtée.";
    if (error) return error;
    if (closed || !streaming) return @"La connexion audio a été interrompue.";
    if (live) return @"Lecture sur l’iPhone.";
    if (!file) NSLog(@"[LegacyAirPlay2] AirPlay 2 tone sent");
    return [NSString stringWithFormat:@"Envoi terminé · %.1f s de PCM décodé%@", frames / (double)SampleRate,
            saved ? @"" : @" · Association non mémorisée"];
}

- (void)submitPIN:(NSString *)pin {
    @synchronized (self) { _pin = [pin copy]; }
}

- (void)stop {
    _cancel.store(true);
    if (_live) {
        LivePcm *output = ActiveOutput.load();
        if (output) output->stop();
    }
}

- (BOOL)forgetReceivers {
    if (_running) return NO;
    OSStatus status = SecItemDelete((__bridge CFDictionaryRef)KeyQuery(CredentialsService, nil));
    return status == errSecSuccess || status == errSecItemNotFound;
}
@end
