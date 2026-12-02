// SPDX-License-Identifier: Apache-2.0
#include "../core/LivePcm.hpp"
#include <array>
#include <cstdio>

#define CHECK(condition) do { \
    if (!(condition)) { std::fprintf(stderr, "Failed at line %d: %s\n", __LINE__, #condition); return 1; } \
} while (false)

int main() {
    LivePcm tap(8);
    const std::array<int16_t, 4> original{-100, 100, -200, 200};
    std::array<int16_t, 4> received{};

    CHECK(!tap.offer(original.data(), 2, 2, 44100));
    tap.start();
    CHECK(tap.offer(original.data(), 2, 2, 44100));
    CHECK(tap.samples.tryPop(received));
    CHECK(received == original);

    CHECK(!tap.offer(original.data(), 2, 1, 44100));
    CHECK(tap.failed() == LivePcm::Failure::Format);
    CHECK(!tap.offer(original.data(), 2, 2, 44100));
    tap.reset();
    CHECK(tap.failed() == LivePcm::Failure::None);

    tap.start();
    CHECK(tap.offer(original.data(), 2, 2, 44100));
    CHECK(tap.offer(original.data(), 2, 2, 44100));
    CHECK(!tap.offer(original.data(), 2, 2, 44100));
    CHECK(tap.failed() == LivePcm::Failure::Overrun);
    tap.reset();
    CHECK(tap.samples.availableRead() == 0);
    tap.start();
    tap.stop();
    CHECK(!tap.offer(original.data(), 2, 2, 44100));
    return 0;
}
