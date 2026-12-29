#pragma once

#include <stdint.h>

static constexpr uint16_t SPEED_UNAVAILABLE = 0xFFFF;
static constexpr uint32_t SPEED_WHEEL_STALE_MS = 500;
static constexpr uint32_t SPEED_OBD_STALE_MS = 3000;

// Speeds are in tenths of km/h; unsigned subtraction also handles millis() wrap.
inline uint16_t select_vehicle_speed(uint32_t now, bool wheelSeen,
                                     uint32_t wheelTime, uint16_t wheelSpeed,
                                     bool obdSeen, uint32_t obdTime, uint16_t obdSpeed) {
    if (wheelSeen && now - wheelTime <= SPEED_WHEEL_STALE_MS) return wheelSpeed;
    if (obdSeen && now - obdTime <= SPEED_OBD_STALE_MS) return obdSpeed;
    return SPEED_UNAVAILABLE;
}
