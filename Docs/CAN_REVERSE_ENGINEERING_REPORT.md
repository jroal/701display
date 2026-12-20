# CAN Reverse Engineering Report

## 1. Scope and evidence

This report documents the reverse engineering performed for the 2023 US Husqvarna 701 (Euro 4) motorcycle CAN bus. The implementation is for a 500 kbit/s bus in the project firmware and uses standard two-byte CAN addressing with eight-byte data frames.

Evidence used:

- Firmware implementation: [`src/main.cpp`](../src/main.cpp)
- BLE output and packet layout: [`src/ble_telemetry.h`](../src/ble_telemetry.h), [`src/ble_telemetry.cpp`](../src/ble_telemetry.cpp)
- Android telemetry decoder: [`APK/mobile_701/lib/telemetry.dart`](../APK/mobile_701/lib/telemetry.dart)
- BLE documentation: [`BLE_Protocol.md`](BLE_Protocol.md)
- Project change history: [`changelog.md`](../changelog.md)
- CAN capture files: [`Logs/`](../Logs/)
- Runtime evidence: [`Logs/error.txt`](../Logs/error.txt)

At the time this report was compiled, the captures contain 12,534,929 CAN rows across 105 capture CSVs and 244 distinct CAN identifiers. The capture inventory includes 105 files from normal capture modes and older capture sets. It is not a complete DBC/database of every vehicle module. Most IDs in this repository are recorded but have no confirmed signal definition.

All CAN byte positions below use zero-based indexing. Values described as `unverified` or `not decoded` are not supported by OEM documentation in this repository.

## 2. Overall status summary

| Area | Decoded/defined parameters | Derived or partly decoded parameters | Not decoded |
|---|---|---|---|
| Engine UDS/OBD-II | Coolant temperature, RPM, vehicle speed, MAP, IAT | Fuel consumption, fuel remaining, fuel percent, fuel economy/range | Most raw engine frames and any unidentified PIDs |
| ABS-related periodic frames | Front-wheel speed, ABS mode/on/off-road, gear, side stand | Distance traveled, ABS `moving` condition | ABS OFF reliable signal, most bytes in 0x120-0x129, 0x12C, 0x12E, and other ABS/engine IDs |
| Off-road ABS control | 0x300 activation request format and timing | — | ABS 0x300 full protocol beyond activation payload |
| Other captures | CAN traffic identity/occurrence | — | 230+ observed IDs not intentionally mapped |

## 3. Engine data

### 3.1 UDS/OBD-II transport

The engine ECU is queried using CAN identifier `0x7DF` with a broadcast Mode 01 request:

```text
02 01 <PID> AA AA AA AA AA
```

- Byte 0: `0x02`, number of additional data bytes
- Byte 1: `0x01`, Service/Mode 01
- Byte 2: requested PID
- Bytes 3-7: padding `0xAA`

Responses are accepted from `0x7E8` through `0x7EF`. A response is recognized when byte 1 is `0x41`, and the PID is in byte 2.

Implementation: [`sendUDSPIDRequest()`](../src/main.cpp:929), [`UDS polling scheduler`](../src/main.cpp:1048), [`response decoder`](../src/main.cpp:1171).

The poll periods are:

| PID | Meaning | Request period | Confidence |
|---|---|---:|---|
| `0x0C` | Engine RPM | 250 ms | Defined and decoded |
| `0x0B` | Intake manifold absolute pressure (MAP) | 500 ms | Defined and decoded |
| `0x0D` | Vehicle speed | 500 ms | Defined and decoded |
| `0x05` | Engine coolant temperature | 1000 ms | Defined and decoded |
| `0x0F` | Intake air temperature (IAT) | 1000 ms | Defined and decoded |

These PIDs were intentionally requested at low frequency because each request is transmitted on the bus. The scheduler chooses the most overdue PID and also enforces a 100 ms minimum gap.

### 3.2 Engine RPM

Source:

- PID: `0x0C`
- Response: bytes 3-4, unsigned 16-bit big-endian
- Formula: `raw / 4`
- Unit: RPM

The implementation calculates:

```text
rawRPM = (data[3] << 8) | data[4]
RPM = rawRPM / 4
```

The result is the standard RPM display value and is stored in `liveData.engineRPM`.

- Status: **defined and decoded**
- Polling: 250 ms
- BLE: little-endian `uint16_t` at offsets 1-2
- Display: `RPM`

### 3.3 Coolant temperature

Source:

- PID: `0x05`
- Response: byte 3
- Formula: `byte - 40`
- Unit: °C

- Status: **defined and decoded**
- Polling: 1000 ms
- BLE: signed 16-bit little-endian at offsets 3-4
- Android additionally calculates Fahrenheit: `°C × 9/5 + 32`

### 3.4 Intake air temperature

Source:

- PID: `0x0F`
- Response: byte 3
- Formula: `byte - 40`
- Unit: °C

- Status: **defined and used by fuel estimate**
- Polling: 1000 ms
- Default before a valid response: 25 °C

The IAT is not shown directly as a dashboard parameter. It is used in ideal-gas density calculation for fuel consumption.

### 3.5 Intake manifold absolute pressure

Source:

- PID: `0x0B`
- Response: byte 3
- Formula: direct byte value
- Unit: kPa

- Status: **defined and used by fuel estimate**
- Polling: 500 ms
- Default before a valid response: 0 kPa

MAP is also used to select a row in the volumetric-efficiency map.

### 3.6 OBD vehicle speed

Source:

- PID: `0x0D`
- Response: byte 3
- Formula: direct byte value
- Unit: km/h

- Status: **defined and decoded**
- Polling: 500 ms
- Accuracy: integer km/h, approximately 1.5 Hz response

The project does not display this OBD speed directly. It uses:

1. The 100 Hz ABS front-wheel frame for primary distance calculation.
2. OBD speed only as a fallback for distance if fresh wheel speed is unavailable.
3. OBD speed to set `absMoved` and to help decide when to stop an off-road ABS request.

### 3.7 Fuel consumption estimate

There is no direct fuel-rate or MAF parameter in the implemented protocol. Fuel use is estimated by speed-density:

```text
air density (kg/m³) = MAP / (0.287 × temperature_kelvin)
air mass flow (g/s) =
    density × VE × displacement × RPM / 120
fuel flow (L/h) =
    air mass flow / 14.7 / 745 × 3600
```

Project constants:

| Constant | Value |
|---|---:|
| Fuel tank capacity | 13.0 L |
| Engine displacement | 0.693 L |
| AFR | 14.7 |
| Fuel density | 745 g/L |
| VE calibration | 10 × 9 lookup table |

The VE table is bilinearly interpolated across MAP bins `20-110 kPa` and RPM bins `1600-9000 RPM`.

- Status: **derived/calculated, not a directly decoded engine parameter**
- Inputs: RPM, MAP, IAT
- Calibration: explicitly marked for calibration against real fill-ups
- Persistence: consumed liters and distance are stored every 30 seconds and at fill/reset events

The default assumptions and VE table are in [`src/main.cpp:32-68`](../src/main.cpp:32).

### 3.8 Remaining fuel

Calculated by:

```text
remaining = 13 L - consumed L + manually_added L
```

The result is clamped to zero at the low end and never exceeds the 13 L capacity.

- Status: **derived**
- BLE: centiliters, 0.01 L, little-endian
- Fuel percent: `remaining / 13 × 100`, clamped 0-100
- Reset: clears consumed, distance, and added fuel
- Add-fuel: adds a user-entered amount without changing consumed fuel or MPG basis

### 3.9 Fuel economy and range

Average MPG is calculated as:

```text
MPG = distance_miles / fuel_consumed_gallons
range_miles = remaining_gallons × MPG
```

- Status: **derived/calculated**
- Distance source: ABS front-wheel frame first, OBD speed fallback
- BLE economy: MPG × 10, represented as an unsigned 16-bit little-endian value
- Range: app-only derivation; it is not transported separately

## 4. ABS and wheel data

### 4.1 Front-wheel speed

CAN identifier:

- `0x12B`
- 8-byte data
- 100 Hz in captures
- Bytes 0-1: unsigned 16-bit front-wheel value, big-endian

Formula:

```text
rawFront = (data[0] << 8) | data[1]
frontKmh = rawFront / 17.77
```

The project fitted `17.77 counts per km/h` against OBD PID `0x0D` across captures.

- Status: **empirically fitted/decoded**
- Not an OEM-confirmed scale in the repository
- Primary data for distance
- Stale threshold: 500 ms
- Maximum frame gap for integration: 200 ms

Distance is integrated only from front-wheel speed, so rear-wheel spin does not add distance:

```text
distance_km += frontKmh × frameDeltaMs / 3,600,000
```

This parameter is not transmitted in the BLE packet; it is exposed only through its effects on fuel economy/range.

### 4.2 Rear-wheel speed

CAN `0x12B`, bytes 2-3 are mentioned in the firmware comment as rear wheel. The project reads only the front wheel:

- Status: **observed layout, partial/unverified interpretation**
- Bytes 0-1: used as front wheel
- Bytes 2-3: not decoded for display or calculations
- Bytes 4-7: not decoded

The comment should not be treated as a fully validated OEM signal table.

### 4.3 ABS mode

CAN identifier:

- `0x12A`
- Byte 2, bit 0

Decoder:

```text
mode = (data[2] & 0x01) ? off-road : on
```

- Status: **empirically defined and decoded**
- `0`: ABS on
- `1`: ABS off-road
- `2`: ABS off value reserved in BLE/UI; no longer inferred from CAN

The 0x12A decoder is in [`src/main.cpp:1126`](../src/main.cpp:1126).

In captures, 0x12A has 527,365 frames across 105 capture CSVs.

### 4.4 Former ABS-OFF inference

The project previously inferred ABS OFF from CAN `0x129`, byte 0, bit 3.

That inference was removed because:

- The bit remains low whenever the bike is idle after moving.
- It falsely reports ABS OFF for normal operating conditions.
- The repository does not contain a reliable positive ABS-OFF signal.

As a result:

- Status: **attempted but rejected/not defined**
- CAN `0x129`: no active decoder
- BLE ABS mode `2` remains possible only as an internal status category and is not set reliably by the bike signal

The removal is documented in [`changelog.md`](../changelog.md) and at [`src/main.cpp:1136`](../src/main.cpp:1136).

### 4.5 Off-road ABS activation request

CAN identifier:

- `0x300`
- 8-byte frame
- Payload copied from the aftermarket Veridian cruise control capture:

```text
0F 00 00 00 00 00 00 00
```

Behavior:

- Transmitted every 100 ms
- Handshake/watch period: 300 ms
- Retry period: 2000 ms
- Intended to take effect on the next key cycle
- Transmission stops if:
  - the request is turned off,
  - another module is seen transmitting 0x300,
  - or the bike reports moving

The project only sends this frame when the persisted user setting requests off-road ABS.

- Status: **activation payload empirically known**
- The general 0x300 ABS protocol is **not decoded**
- Byte 0 `0x0F` is the only payload byte assigned meaning
- Off-road activation is not permanent in firmware: key cycle is required

Implementation: [`src/main.cpp:141-145`](../src/main.cpp:141), [`handshake/transmission`](../src/main.cpp:1360).

### 4.6 Gear

CAN identifier:

- `0x540`
- Byte 3
- Valid values: 0-6

Values:

| Byte value | Decoded meaning |
|---:|---|
| 0 | Neutral |
| 1-6 | Gears 1-6 |
| 7 | Reserved in source comment as "shift in progress" |
| Other | Ignored |

- Status: **decoded/partially confirmed**
- Shift-in-progress behavior is only a source comment and is not currently accepted into `currentGear`
- BLE: gear value at offset 5

The implementation is in [`src/main.cpp:1164`](../src/main.cpp:1164).

### 4.7 Side stand

CAN identifier:

- `0x540`
- Byte 4
- Bit 0

The project marks:

- Bit set and index value 0x11: **side stand up**
- Bit clear and index value 0x10: **side stand down**

Runtime evidence logs confirm both transitions:

- `byte4=0x10` -> down
- `byte4=0x11` -> up

- Status: **empirically confirmed in captured motorcycle data**
- Code comment: this signal was initially labeled unverified, but runtime capture/error evidence verifies the observed `0x10/0x11` states
- BLE: state `0` unknown, `1` down, `2` up
- A third-party or second motorcycle may have a different bit definition

Implementation: [`src/main.cpp:91-97`](../src/main.cpp:91), [`decoder`](../src/main.cpp:1151).

## 5. BLE and UI exposure

The firmware consolidates the decoded values into a 12-byte telemetry packet:

| Offset | Type | Parameter | Status |
|---:|---|---|---|
| 0 | u8 | BLE protocol version | Defined |
| 1-2 | u16 little-endian | Engine RPM | Decoded |
| 3-4 | i16 little-endian | Coolant temperature, °C | Decoded |
| 5 | u8 | Gear | Decoded |
| 6 | u8 bitfield | CAN active, ABS mode, side stand, off-road request | Mixed/decoded |
| 7-8 | u16 little-endian | Remaining fuel, 0.01 L | Derived |
| 9 | u8 | Fuel percent | Derived |
| 10-11 | u16 little-endian | Economy, 0.1 MPG | Derived |

CAN active is true after a valid UDS response was received.

Protocol details are maintained in [`Docs/BLE_Protocol.md`](BLE_Protocol.md).

## 6. Observed CAN IDs and decode status

### 6.1 Actively or partly decoded

| CAN ID | System | Parameter(s) | Status |
|---|---|---|---|
| `0x300` | ABS activation | Off-road activation request | Payload/value known; full protocol unknown |
| `0x540` | Engine/ABS or instrument side | Gear; side stand | Gear partially decoded, side stand empirically confirmed |
| `0x541` | Unknown/possibly companion frame | Unknown | Not decoded |
| `0x129` | ABS | Former ABS-OFF bit attempted | Rejected; no active decoder |
| `0x12A` | ABS | Off-road mode bit | Decoded |
| `0x12B` | ABS | Front/rear wheel data | Front 16-bit value fitted, rear bytes not used |
| `0x7DF` | Diagnostic request | Broadcast UDS request | Defined |
| `0x7E8-0x7EF` | Engine diagnostic | UDS response/PID | Response and five PIDs defined |

### 6.2 High-volume observed IDs that remain unimplemented

The following IDs have many frames in the captures but are not assigned a parameter in firmware:

| CAN ID | Frames | Capture files | Status |
|---|---:|---:|---|
| `0x120` | 1,315,958 | 105 | Not decoded |
| `0x121` | 1,315,951 | 105 | Not decoded |
| `0x128` | 1,318,254 | 105 | Not decoded |
| `0x129` | 1,315,942 | 105 | ABS OFF hypothesis rejected |
| `0x12C` | 65,097 | 46 | Not decoded |
| `0x12E` | 325,557 | 46 | Not decoded |
| `0x174` | 651,148 | 46 | Not decoded |
| `0x178` | 651,147 | 46 | Not decoded |
| `0x17C` | 651,142 | 46 | Not decoded |
| `0x290` | 651,150 | 46 | Not decoded |
| `0x450` | 130,230 | 46 | Not decoded |
| `0x540` | 263,202 | 105 | Gear/side stand partly decoded |
| `0x541` | 263,081 | 105 | Not decoded |
| `0x550` | 130,231 | 46 | Not decoded |
| `0x5A0` | 65,102 | 46 | Not decoded |

These counts are capture-aggregate observations, not necessarily distinct real vehicle signals or sample counts per second.

### 6.3 Additional observed periodic IDs

The capture inventory also contains periodic or experimental traffic in these ranges:

- Engine/UDS: `0x700-0x75F`, `0x7C0-0x7DF`, `0x7E9`, `0x7EA`
- Diagnostic functional/request traffic: `0x7DF`
- Other lower-priority periodic IDs: `0x12A`, `0x12B`, `0x300`, `0x540`, `0x541`

The `0x700-0x75F` and `0x7C0-0x7DF` groups were primarily generated by diagnostic PID sweeps and are 16-frame TX observations in one capture. They do not represent 16 separate confirmed response parameters.

No parameter mapping exists in the repository for these IDs. A CAN ID can exist in captures and still be:

- another module's status frame,
- a duplicate or redundant copy,
- diagnostic TX traffic,
- a checksum or sequence field,
- a manufacturer/private frame,
- or a signal whose meaning cannot be inferred without controlled tests.

## 7. Undefined or unconfirmed parameters

The following items are not considered decoded by this repository:

The standard SAE J1979 Mode 01 PIDs below describe diagnostic requests, not mappings
of periodic CAN frames. A defined PID does not establish that this motorcycle supports
it. Supported-PID bitmaps can be requested using `0x00`, `0x20`, and `0x40`. A dash
means no related standard PID is listed here.

| Parameter/area | Evidence | Current status | Related standard Mode 01 PID |
|---|---|---|---|
| Throttle position | No `0x11` PID polling in implementation | Not found/decoded | `0x11` throttle position |
| Engine load | No Mode 01 `0x04` PID polling | Not found/decoded | `0x04` calculated engine load |
| Fuel level sender | No direct CAN/DTC mapping | Not decoded | `0x2F` fuel tank level input |
| Fuel pressure | No direct PID mapping | Not decoded | `0x0A` fuel pressure; `0x22`/`0x23` fuel rail pressure |
| Fuel injection volume/timing | No direct PID mapping | Not decoded | `0x5D` injection timing; `0x5E` engine fuel rate, not injection volume per stroke |
| Battery voltage | No decoded CAN PID or frame | Not decoded | `0x42` control module voltage, which may differ from battery voltage |
| Oil temperature/pressure | No decoded CAN PID or frame | Not decoded | `0x5C` engine oil temperature |
| Lean angle | No decoded CAN PID or frame | Not decoded | — |
| Brake switch/pressure | No confirmed frame or bit | Not decoded | — |
| ABS wheel sensor fault | No confirmed frame or bit | Not decoded | — |
| ABS lamps or warning state | No decoded frame | Not decoded except requested off-road state | — |
| Traction control | No decoded CAN PID or frame | Not decoded | — |
| Gear sensor raw alternate values | `0x540` byte 3 is used; full frame remains unknown | Partially decoded | — |
| Clutch switch | No confirmed frame or bit | Not decoded | — |
| Lambda/O2 sensor | No PID polling | Not decoded | `0x14`–`0x1B` oxygen sensor voltage/trim; `0x24`–`0x2B` lambda/voltage |
| MAF | Project explicitly does not receive MAF | Not decoded | `0x10` MAF air flow rate |
| RPM raw 0x540/other copies | Only PID `0x0C` is used | Not decoded for alternate frames | `0x0C` engine RPM, already used |
| Speed raw 0x540/other copies | Only PID `0x0D` and `0x12B` are used | Not decoded for alternate frames | `0x0D` vehicle speed, already used |
| Full ABS `0x129` frame | Byte 0 bit 3 tested and rejected | Not decoded | — |
| Full ABS `0x12A` frame | Only byte 2 bit 0 used | Other bytes unknown | — |
| Full wheel `0x12B` frame | Only bytes 0-1 used | Other bytes unknown | — |
| Full side/gear `0x540` frame | Bytes 3-4 used | Other bytes unknown | — |
| `0x541` and all high-volume unknown IDs | Captured but no controlled mapping | Not decoded | — |

## 8. Reverse-engineering confidence and limitations

### High confidence

- UDS PID `0x0C`, `0x0D`, `0x05`, `0x0F`, and `0x0B` response formats.
- 0x12A byte 2 bit 0 as off-road mode.
- 0x540 byte 3 as gear.
- 0x540 byte 4 bit 0 as a side-stand state, with observed `0x10` down and `0x11` up.
- 0x300 activation payload `0F 00...`.

### Empirical/fitted

- 0x12B raw front wheel divided by 17.77 counts/km/h.
- ABS off-road detection from 0x12A.
- VE table and fuel-speed-density estimation.

These values should be treated as motorcycle- and calibration-dependent.

### Explicitly rejected

- ABS OFF inferred from 0x129 byte 0 bit 3.

### Unknown

- The majority of the 244 observed IDs.
- OEM meaning for most bytes in 0x12B, 0x540, 0x541, 0x12A, and 0x129.
- Most unknown IDs in 0x120-0x300 and other diagnostic ranges.

## 9. Recommended next reverse-engineering steps

1. Use controlled, reproducible captures for throttle, brake, clutch, speed, gear, and stand changes.
2. Capture wheel-speed and OBD speed side-by-side to improve the 17.77 factor.
3. Identify ECU and ABS arbitration IDs from TX/RX behavior rather than assuming module ownership.
4. Build a DBC only after controlled changes isolate each signal; do not add values based only on visual correlation.
5. Re-test ABS OFF using a proven physical indication and a key-cycle/ABS-prove-out sequence.
6. For gear, correlate 0x540 byte 3 against neutral and gears 1-6 under acceleration/deceleration.
7. For 0x540 byte 4, test stand down/up while stationary and riding; preserve multiple captures to detect false correlations.
8. For remaining unknown periodic frames, compare idle, cold start, warm idle, RPM sweep, MAP change, braking, and wheel rotation.

## 10. Evidence notes

- [`main.cpp:91-102`](../src/main.cpp:91) declares 0x540 and 0x12B parameters and marks side stand unverified.
- [`main.cpp:141-145`](../src/main.cpp:141) declares the 0x300 off-road request.
- [`main.cpp:1052-1054`](../src/main.cpp:1052) defines the UDS PID poll set.
- [`main.cpp:1126-1168`](../src/main.cpp:1126) defines ABS, wheel, gear, and stand decoding.
- [`main.cpp:1171-1237`](../src/main.cpp:1171) defines UDS response decoding and fuel estimation.
- [`error.txt`](../Logs/error.txt) provides runtime evidence of 0x540 side stand `0x10/0x11` transitions and off-road TX behavior.
- [`BLE_Protocol.md`](BLE_Protocol.md) defines the downstream data contract.
