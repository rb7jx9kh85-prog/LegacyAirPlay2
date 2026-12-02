// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "ring_buffer.h"
#include <atomic>
#include <cstdint>
#include <sched.h>
#include <span>

class LivePcm {
public:
    enum class Failure { None, Format, Overrun };

    explicit LivePcm(size_t capacity = 131072) : samples(capacity) {}

    void reset() {
        active.store(false);
        // Only the network worker waits. The audio callback always tries once.
        while (writer.test_and_set(std::memory_order_acquire)) sched_yield();
        samples.reset();
        failure.store(Failure::None);
        writer.clear(std::memory_order_release);
    }

    void start() { active.store(true); }
    void stop() { active.store(false); }

    bool offer(const int16_t *data, size_t frames, unsigned channels, double rate) {
        if (!active.load() || !data || !frames || writer.test_and_set(std::memory_order_acquire)) return false;
        bool accepted = false;
        if (active.load()) {
            constexpr unsigned stereo = 2;
            if (rate != 44100.0 || channels != stereo) {
                failure.store(Failure::Format);
                stop();
            } else if (frames <= samples.capacity() / stereo &&
                       samples.tryPush(std::span<const int16_t>(data, frames * stereo))) {
                accepted = true;
            } else {
                failure.store(Failure::Overrun);
                stop();
            }
        }
        writer.clear(std::memory_order_release);
        return accepted;
    }

    Failure failed() const { return failure.load(); }
    fxchain::RingBuffer<int16_t> samples;

private:
    std::atomic<bool> active{false};
    std::atomic<Failure> failure{Failure::None};
    std::atomic_flag writer = ATOMIC_FLAG_INIT;
};
