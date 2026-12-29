# CAN Reverse Engineering Report

## 1. Scope and evidence

This report documents the reverse engineering performed for the 2023 US Husqvarna 701 (Euro 4) motorcycle CAN bus. The implementation uses a 500 kbit/s bus and standard 11-bit CAN identifiers, generally with eight-byte data frames.

Evidence used:

- Firmware implementation: [`src/main.cpp`](../src/main.cpp)
- BLE output and packet layout: [`src/ble_telemetry.h`](../src/ble_telemetry.h), [`src/ble_telemetry.cpp`](../src/ble_telemetry.cpp)
- Android telemetry decoder: [`APK/mobile_701/lib/telemetry.dart`](../APK/mobile_701/lib/telemetry.dart)
- BLE documentation: [`BLE_Protocol.md`](BLE_Protocol.md)
- Project change history: [`changelog.md`](../changelog.md)
- CAN capture files: [`Logs/`](../Logs/)
- Runtime evidence: [`Logs/error.txt`](../Logs/error.txt)

The inventory in section 6 examines all 135 `CAN*.csv` files under `Logs/`: 12,534,928 complete rows and 244 distinct numeric identifiers. One additional row is truncated and excluded. The 244 are **CAN identifiers, not 244 parameters**: many are diagnostic sweep transmissions, and one frame can carry several signals. The captures use different logging filters and do not form a complete DBC/database.

All CAN byte positions below use zero-based indexing. Values described as `unverified` or `not decoded` are not supported by OEM documentation in this repository.

## 2. Overall status summary

| Area | Decoded/defined parameters | Derived or partly decoded parameters | Not decoded |
|---|---|---|---|
| Engine OBD-II Mode 01 | Coolant temperature, RPM, vehicle speed, MAP, IAT decoded in firmware; additional standardized PID responses observed | Fuel consumption, fuel remaining, fuel percent, fuel economy/range | Most raw engine frames; additional PID responses not decoded by firmware |
| ABS-related periodic frames | Front-wheel speed, ABS mode/on/off-road, gear, side stand | Distance traveled, ABS `moving` condition | ABS OFF reliable signal, most bytes in 0x120-0x129, 0x12C, 0x12E, and other ABS/engine IDs |
| Off-road ABS control | 0x300 activation request format and timing | — | ABS 0x300 full protocol beyond activation payload |
| Other captures | CAN traffic identity/occurrence, including diagnostic probes | — | Most received periodic frame payloads remain unmapped |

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

In captures, 0x12A has 527,365 frames across 105 capture CSVs; its observed average rate is 20.00 Hz (section 6).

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

The firmware consolidates the decoded values into a 14-byte protocol 4 telemetry packet:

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
| 12-13 | u16 little-endian | Vehicle speed, 0.1 km/h (`0xFFFF` unavailable) | Front wheel, falling back to OBD |

CAN active is true after a valid UDS response was received.

Protocol details are maintained in [`Docs/BLE_Protocol.md`](BLE_Protocol.md).

## 6. Observed CAN IDs and decode status

### 6.1 How to read the tables

**Yes:** the captures contain standard Mode 01 responses beyond the five PIDs decoded by the firmware. A PID is the byte *inside* a diagnostic message; its numerical resemblance to a CAN identifier does not identify a signal in a periodic frame. All positive Mode 01 responses found here use response CAN ID `0x7EA`, with `41 <PID>` in bytes 1-2. The table below lists every observed PID, not just the implemented ones.

Rates in both tables are **observed averages in Hz**, not guaranteed bus rates or configured poll rates. For each identifier/direction or response PID, the rate is `1000 × sum(count - 1) / sum(last timestamp - first timestamp)` over individual files with at least two records and a positive span; timestamps are milliseconds. Single records contribute to counts but not rates. Inter-file gaps are excluded; gaps within a file are included. Diagnostic sweep rates describe polling in that capture, not spontaneous broadcast rates. Filtering, dropped frames, and changing capture conditions can bias these averages.

The CSV `extended=1` is used by these captures to mark locally logged TX, including attempted diagnostic probes; it does not mean these rows prove that 29-bit messages were sent or successfully transmitted. `RX` below means `extended=0`. Regular firmware Mode 01 requests are not necessarily logged. The single truncated row in [`CAN10092026_1015_1.csv`](../Logs/old/CAN10092026_1015_1.csv) is excluded, explaining why the `0x12E` total is one lower than in the earlier report.

### 6.2 Mode 01 responses observed on `0x7EA`

`A`, `B`, etc. are data bytes starting at CAN byte 3; `A:B` means `256 × A + B`. The five **firmware** rows are actively polled and decoded; the other rows were observed in the diagnostic sweep in [`CAN10092026_1149.csv`](../Logs/old/CAN10092026_1149.csv), but are not currently decoded by the firmware. A standard definition and an observed response do not independently validate sensor accuracy or physical interpretation on this motorcycle. PID names and basic formulas follow the public [Mode 01 PID reference](https://en.wikipedia.org/wiki/OBD-II_PIDs).

| PID | Standard meaning / interpretation | Standard value or encoding | Firmware | Responses | Files | Observed Hz |
|---|---|---|---|---:|---:|---:|
| `0x00` | Supported PIDs `0x01-0x20` | Bitmap | Not decoded | 6 | 1 | 0.029 |
| `0x01` | Monitor status since DTC clear | MIL, DTC count and readiness bits | Not decoded | 6 | 1 | 0.029 |
| `0x02` | Freeze-frame DTC, commonly defined for Mode 02 | Two-byte DTC; Mode 01 meaning unconfirmed | Not decoded | 5 | 1 | 0.023 |
| `0x03` | Fuel system status | Two enumerated status bytes | Not decoded | 6 | 1 | 0.029 |
| `0x04` | Calculated engine load | `100 × A / 255` % | Not decoded | 6 | 1 | 0.029 |
| `0x05` | Coolant temperature | `A - 40` °C | Decoded | 26,635 | 104 | 1.011 |
| `0x06` | Short-term fuel trim, bank 1 | `100 × A / 128 - 100` % | Not decoded | 6 | 1 | 0.029 |
| `0x0B` | Intake manifold absolute pressure | `A` kPa | Decoded | 42,191 | 85 | 1.704 |
| `0x0C` | Engine speed | `A:B / 4` rpm | Decoded | 103,460 | 104 | 3.929 |
| `0x0D` | Vehicle speed | `A` km/h | Decoded | 45,108 | 104 | 1.713 |
| `0x0E` | Ignition timing advance | `A / 2 - 64` degrees | Not decoded | 3 | 1 | 0.029 |
| `0x0F` | Intake air temperature | `A - 40` °C | Decoded | 23,787 | 85 | 0.961 |
| `0x11` | Throttle position | `100 × A / 255` % | Not decoded | 5 | 1 | 0.023 |
| `0x12` | Commanded secondary air status | Enumerated status | Not decoded | 6 | 1 | 0.029 |
| `0x13` | Oxygen sensors present | Sensor bitmap | Not decoded | 6 | 1 | 0.029 |
| `0x14` | Oxygen sensor 1 voltage / short-term trim | `A / 200` V; `100 × B / 128 - 100` %, if `B != 0xFF` | Not decoded | 4 | 1 | 0.018 |
| `0x1C` | OBD standards claimed | Enumerated standard | Not decoded | 6 | 1 | 0.029 |
| `0x20` | Supported PIDs `0x21-0x40` | Bitmap | Not decoded | 3 | 1 | 0.012 |
| `0x21` | Distance with MIL on | `A:B` km | Not decoded | 5 | 1 | 0.029 |
| `0x2E` | Commanded evaporative purge | `100 × A / 255` % | Not decoded | 6 | 1 | 0.029 |
| `0x33` | Barometric pressure | `A` kPa | Not decoded | 6 | 1 | 0.029 |
| `0x40` | Supported PIDs `0x41-0x60` | Bitmap | Not decoded | 6 | 1 | 0.029 |
| `0x41` | Monitor status this drive cycle | Readiness bits | Not decoded | 5 | 1 | 0.023 |
| `0x42` | Control module voltage | `A:B / 1000` V | Not decoded | 6 | 1 | 0.029 |
| `0x45` | Relative throttle position | `100 × A / 255` % | Not decoded | 6 | 1 | 0.029 |
| `0x51` | Fuel type | Enumerated fuel type | Not decoded | 5 | 1 | 0.023 |
| `0x5A` | Relative accelerator pedal position | `100 × A / 255` % | Not decoded | 5 | 1 | 0.029 |
| `0x5D` | Fuel injection timing | `A:B / 128 - 210` degrees | Not decoded | 6 | 1 | 0.029 |
| `0x60` | Supported PIDs `0x61-0x80` | Bitmap | Not decoded | 6 | 1 | 0.029 |
| `0x6C` | Commanded throttle actuator control and relative throttle position | Five-byte structured response | Not decoded | 6 | 1 | 0.029 |

The ECU's observed supported-PID responses are `00: FC 3E F0 11`, `20: 80 04 20 01`, `40: C8 00 80 49`, and `60: 00 10 00 00`. They advertise the PID numbers in the table, including the continuation bitmap PIDs. The `0x02` positive response and advertised bit are evidence of this ECU's behavior, but Mode 01 interpretation is not assumed because references differ on its applicability. The request sweep itself was logged as TX; missing or unsuccessful responses must not be interpreted as a complete support test. In particular, the `0x0E` and `0x20` rates above are based on only three responses each.

### 6.3 Complete observed CAN identifier inventory

Each numeric ID observed in a complete row is covered below. A range denotes **every individual ID in that range**, with the stated count and rate applying to each ID, not the range total. Multiple rows for the same ID separate received traffic from logged TX attempts. Rates for diagnostic groups are averages across their active spans, including pauses between sweeps.

| CAN ID | Direction | Recorded frames | Files | Observed Hz | Known meaning / status |
|---|---|---:|---:|---:|---|
| `0x120` | RX | 1,315,958 | 105 | 49.902 | Unknown |
| `0x121` | RX | 1,315,951 | 105 | 49.902 | Unknown |
| `0x128` | RX | 1,318,254 | 105 | 49.989 | Unknown |
| `0x129` | RX | 1,315,942 | 105 | 49.901 | ABS-OFF hypothesis rejected |
| `0x12A` | RX | 527,365 | 105 | 19.998 | ABS off-road mode, byte 2 bit 0; remaining bits unknown |
| `0x12B` | RX | 2,636,606 | 105 | 99.981 | Front-wheel speed fitted from bytes 0-1; rear-wheel interpretation unverified |
| `0x12C` | RX | 65,097 | 46 | 9.998 | Unknown |
| `0x12E` | RX | 325,556 | 46 | 49.996 | Unknown |
| `0x174` | RX | 651,148 | 46 | 99.995 | Unknown |
| `0x178` | RX | 651,147 | 46 | 99.995 | Unknown |
| `0x17C` | RX | 651,142 | 46 | 99.994 | Unknown |
| `0x290` | RX | 651,150 | 46 | 99.995 | Unknown |
| `0x300` | RX | 1,008 | 10 | 10.000 | Off-road activation payload known; full protocol unknown |
| `0x300` | Logged TX | 1,306 | 13 | 10.000 | Project off-road activation request |
| `0x450` | RX | 130,230 | 46 | 19.999 | Unknown |
| `0x540` | RX | 263,202 | 105 | 9.980 | Gear and side stand partly decoded; other bytes unknown |
| `0x541` | RX | 263,081 | 105 | 9.976 | Unknown |
| `0x550` | RX | 130,231 | 46 | 19.999 | Unknown |
| `0x5A0` | RX | 65,102 | 46 | 9.999 | Unknown |
| `0x700-0x73F` | Logged TX | 16 each | 1 | 0.129 each | Diagnostic sweep attempts; no mapped vehicle parameter |
| `0x740` | Logged TX | 4,648 | 2 | 8.901 | Diagnostic probes/sweeps; not a periodic vehicle signal |
| `0x741-0x7DE` | Logged TX | 16 each | 1 | 0.129 each | Diagnostic sweep attempts; no mapped vehicle parameter |
| `0x755` | RX | 1 | 1 | — | Unknown; one received frame |
| `0x760` | RX | 4,367 | 2 | 8.362 | Diagnostic traffic observed; payload not mapped to a vehicle signal |
| `0x7DF` | Logged TX | 1,552 | 2 | 5.320 | Diagnostic probes, including Mode 01 requests |
| `0x7E9` | RX | 15 | 1 | 0.121 | Diagnostic positive/negative service replies, not Mode 01 PIDs |
| `0x7EA` | RX | 241,317 | 104 | 9.167 | Mode 01 responses; individual PID rates in section 6.2 |

The sweep range also includes `0x755` and `0x760` as TX; their separate RX rows do not establish that the sweep requests and those RX frames are matched. The `0x7EA` frame rate is the combined rate of all observed PIDs, not the rate of any one measurement.

## 7. Undefined or unconfirmed parameters

The following items are not considered decoded by this repository:

The standard SAE J1979 Mode 01 PIDs below describe diagnostic requests, not mappings
of periodic CAN frames. Section 6.2 distinguishes responses actually observed from
related standard PIDs not observed in the captures. A dash means no related standard
PID is listed here.

| Parameter/area | Evidence | Current status | Related standard Mode 01 PID |
|---|---|---|---|
| Throttle position | `0x11`, `0x45`, and `0x6C` responses observed in sweep | Standard meanings; not decoded by firmware | `0x11`, `0x45`, `0x6C` |
| Engine load | `0x04` response observed in sweep | Standard meaning; not decoded by firmware | `0x04` calculated engine load |
| Fuel level sender | No direct CAN/DTC mapping | Not decoded | `0x2F` fuel tank level input |
| Fuel pressure | No direct PID mapping | Not decoded | `0x0A` fuel pressure; `0x22`/`0x23` fuel rail pressure |
| Fuel injection volume/timing | `0x5D` response observed in sweep; injection volume not mapped | Timing defined by standard, not decoded by firmware | `0x5D` injection timing; `0x5E` engine fuel rate, not injection volume per stroke |
| Battery voltage | `0x42` response observed in sweep | Control module voltage not decoded by firmware; battery voltage not established | `0x42` control module voltage, which may differ from battery voltage |
| Oil temperature/pressure | No decoded CAN PID or frame | Not decoded | `0x5C` engine oil temperature |
| Lean angle | No decoded CAN PID or frame | Not decoded | — |
| Brake switch/pressure | No confirmed frame or bit | Not decoded | — |
| ABS wheel sensor fault | No confirmed frame or bit | Not decoded | — |
| ABS lamps or warning state | No decoded frame | Not decoded except requested off-road state | — |
| Traction control | No decoded CAN PID or frame | Not decoded | — |
| Gear sensor raw alternate values | `0x540` byte 3 is used; full frame remains unknown | Partially decoded | — |
| Clutch switch | No confirmed frame or bit | Not decoded | — |
| Lambda/O2 sensor | `0x13` and `0x14` responses observed in sweep | Sensor bitmap and voltage/trim defined by standard, not decoded by firmware; lambda not observed | `0x14`–`0x1B` oxygen sensor voltage/trim; `0x24`–`0x2B` lambda/voltage |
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

- The payload meanings of most received periodic IDs; the 244 numeric IDs also include logged diagnostic TX attempts.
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
