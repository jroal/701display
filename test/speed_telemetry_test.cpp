#include <cassert>
#include "../src/ble_telemetry.h"
#include "../src/speed_telemetry.h"

int main() {
    assert(select_vehicle_speed(1000, true, 900, 1234, true, 999, 500) == 1234);
    assert(select_vehicle_speed(1400, true, 900, 1234, true, 999, 500) == 1234);
    assert(select_vehicle_speed(1401, true, 900, 1234, true, 999, 500) == 500);
    assert(select_vehicle_speed(3999, false, 0, 0, true, 999, 500) == 500);
    assert(select_vehicle_speed(4000, true, 900, 1234, true, 999, 500) == SPEED_UNAVAILABLE);
    assert(select_vehicle_speed(1000, true, 1000, 0, true, 1000, 500) == 0);
    assert(select_vehicle_speed(10, true, 0xFFFFFFF0u, 42, false, 0, 0) == 42);
    BleSnapshot snapshot{};
    snapshot.speedTenthsKmh = 1234;
    uint8_t packet[BLE_PACKET_SIZE] = {};
    ble_telemetry_pack(snapshot, packet);
    assert(packet[0] == 4 && packet[12] == 0xD2 && packet[13] == 0x04);
    snapshot.speedTenthsKmh = SPEED_UNAVAILABLE;
    ble_telemetry_pack(snapshot, packet);
    assert(packet[12] == 0xFF && packet[13] == 0xFF);
}
