// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

// Feed only PCM already scheduled by the player's normal audio output. True
// means this block was queued for the selected receiver and may be muted locally.
bool LAOfferOutputPCM(const int16_t *samples, size_t frames, unsigned channels, double rate);

#ifdef __cplusplus
}
#endif
