# Husky 701 Display – Owner's Manual

Secondary display and virtual fuel computer for the Husqvarna 701 Enduro (Euro 4). It reads the motorcycle's CAN bus through the OBD port and shows fuel, range, economy, gear, RPM, coolant temperature, ABS mode and side-stand state.

> **Safety:** This is an experimental secondary display. It does not replace the factory dash or fuel warning light. Never operate or adjust it while riding. See the disclaimer in [README.md](README.md) and below.

## Contents

1. [System overview](#1-system-overview)
2. [What you need](#2-what-you-need)
3. [Wiring](#3-wiring)
4. [Installing the firmware](#4-installing-the-firmware)
5. [Installing the Android app](#5-installing-the-android-app)
6. [First-time setup](#6-first-time-setup)
7. [Display screen reference](#7-display-screen-reference)
8. [Functions and settings](#8-functions-and-settings)
9. [Android app settings](#9-android-app-settings)
10. [Versions and compatibility](#10-versions-and-compatibility)
11. [SD card logging (display build)](#11-sd-card-logging-display-build)
12. [Troubleshooting](#12-troubleshooting)
13. [Disclaimer of Warranty and Limitation of Liability](#13-disclaimer-of-warranty-and-limitation-of-liability)

---

## 1. System overview

There are two hardware options. Both run the same CAN/fuel logic and both broadcast live data over Bluetooth Low Energy (BLE) at about 20 Hz.

| | **Display build** | **Headless build** |
|---|---|---|
| Hardware | Waveshare ESP32-S3-Touch-LCD-4.3B (800×480 touchscreen) | Waveshare ESP32-S3-RS485-CAN (no screen) |
| PlatformIO env | `waveshare_esp32s3_43b` | `waveshare_esp32s3_rs485_can` |
| Shows data on | Its own touchscreen **and** the Android app | The Android app only |
| Touch settings | Yes (fuel reset, off-road ABS, clock) | No (use the app) |
| Real-time clock, SD logging | Yes | No |

The Android app (a phone or motorcycle tablet) shows the same dashboard as the 4.3" screen and can change the same settings. There is also a tablet UI mode in the Android app which adds vehicle speed and different UI elements.

## 2. What you need

- Motorcycle: Husqvarna 701 Enduro, Euro 4 (developed on a 2023 US model). The ABS ECU must be working, because the display needs data from both the engine and ABS ECUs.
- One of the ESP32 boards above.
- Power (12 V switched), ground, and the two CAN wires from the bike's OBD/diagnostic port. A T-harness lets other devices (scan tool, cruise control) stay connected.
- Display build: a coin cell battery for the real-time clock. It is required for the ESP32 clock and for data logs. Optionally, a microSD card for data and error logs.
- Android phone/tablet with Bluetooth LE and Google Play (or the ability to sideload).
- For building the firmware yourself: Visual Studio Code with PlatformIO. For a prebuilt install, a Chromium-based browser and a USB cable.

### Parts list

Display version (for development)

| Item | Link |
|---|---|
| Waveshare ESP32-S3 4.3 Display | [https://www.amazon.com/dp/B0DD6VLH1Y](https://www.amazon.com/dp/B0DD6VLH1Y) |
| Sumitomo HM 090 OBD Connector set | [https://www.amazon.com/dp/B0FCLJP2ZY](https://www.amazon.com/dp/B0FCLJP2ZY) |
| Shielded, double twisted pair wiring | [https://www.amazon.com/dp/B0FHPGN8M7](https://www.amazon.com/dp/B0FHPGN8M7) |
| CR927 battery | [https://www.amazon.com/dp/B0DDSW4SF7](https://www.amazon.com/dp/B0DDSW4SF7) |

Headless version (end user)

| Item | Link |
|---|---|
| Waveshare ESP32-S3 CAN control board | [https://www.amazon.com/waveshare-Industrial-Interfaces-Connecting-Protection/dp/B0FNCWZ3D1](https://www.amazon.com/waveshare-Industrial-Interfaces-Connecting-Protection/dp/B0FNCWZ3D1) |
| Sumitomo HM 090 OBD Connector set | [https://www.amazon.com/dp/B0FCLJP2ZY](https://www.amazon.com/dp/B0FCLJP2ZY) |
| Shielded, double twisted pair wiring | [https://www.amazon.com/dp/B0FHPGN8M7](https://www.amazon.com/dp/B0FHPGN8M7) |

Both versions of the ESP32 hardware we used are not sealed so you will need to seal them. We used plastic enclosures for this. Here are some photos of the headless version which we installed in the left front plastic where the tool box was.

<img width="450" height="600" alt="image" src="https://github.com/user-attachments/assets/4d93b583-193d-4ec6-b606-86df9d04a06b" />

<img width="450" height="600" alt="image" src="https://github.com/user-attachments/assets/12de7171-95b4-4434-9609-997ea8a2bbb6" />

We used a Pelican 1010 Micro Case for the headless version. We drilled a hole for the wires and used a grommet to seal the wire harness hole.

I struggled to find a decent enclosure for the display version. I had to cut the back off of a larger enclosure and glue a plastic back on it. Then I drilled a hole for the harness and used a grommet to seal it. I also have the harness hole pointing down to reduce the likelihood of water entry. I started with this enclosure: [https://www.amazon.com/dp/B07PK8K8S2](https://www.amazon.com/dp/B07PK8K8S2).

<img width="988" height="744" alt="image" src="https://github.com/user-attachments/assets/f19a12c9-eb04-46e2-8c69-0355600f7db1" />


[Back to Table of Contents](#contents)

## 3. Wiring

Connect the ESP32 hardware to the OBD port:

1. **Power**: switched 12 V (key-on) and ground, through the board's supply input.
2. **CAN High / CAN Low**: to the CAN pins of the OBD connector.

The 4 wires you need are the same 4 wires at the OBD port. The CAN bus runs at **500 kbps**. Do not power the board from an always-on feed unless you accept the board staying on when the key is off. The CAN wires must be a twisted pair. I used [shielded wire with 2 sets of twisted pairs](https://www.amazon.com/dp/B0FHPGN8M7) for the wiring. Ground the shield at one end.

The OBD connector pinout and wiring diagram is shown below. This is for the headless version showing a simple harness (not the T harness). 

<img width="100%" alt="image" src="https://github.com/user-attachments/assets/b797e9c5-e69a-41de-ac67-fb9a060ec773" />


You can make a T harness that leaves an OBD plug available for a scan tool or other devices to use. Optionally, you can simply connect the ESP32 as shown in the wiring diagram above. 

The Euro 4 connector is a Sumitomo HM 090. You can find kits on [Amazon](https://www.amazon.com/dp/B0FCLJP2ZY) or many other retailers.

> Connecting third-party devices to the diagnostic bus carries risk. Double-check polarity and pin assignments before powering up. Use a voltmeter to confirm power and ground is around 12VDC (positive). A high-impedance (digital) voltmeter can also be used to confirm CAN hi and low by connecting the voltmeter leads to the 2 CAN wires. It should read about 2.5VDC positive. If it shows negative then the positive lead is on the CAN low wire. 

[Back to Table of Contents](#contents)

## 4. Installing the firmware

### Option A – Web installer (no tools)

1. Connect the ESP32 to your computer by USB.
2. Open <https://jroal.github.io/701display/installer.html> in Chrome or Edge.
3. Follow the prompts to select the serial port and flash.

### Option B – PlatformIO

1. Install VS Code and the PlatformIO extension, then open the project folder.
2. Select the environment for your board and upload:

   | Board | Command |
   |---|---|
   | Display (4.3B) | `pio run -e waveshare_esp32s3_43b -t upload` |
   | Headless | `pio run -e waveshare_esp32s3_rs485_can -t upload` |

   In VS Code you can also use **Terminal → Run Task → Build/Upload Headless Hardware**.
3. Do **not** use the `waveshare_esp32s3_43b_capture` environment for normal use. It is a diagnostic build that records every CAN frame.

[Back to Table of Contents](#contents)

## 5. Installing the Android app

- **Google Play:** install it from the [Play Store listing](https://play.google.com/store/apps/details?id=com.jroal.mobile_701_display).
- **Sideload:** build with `flutter build apk --release` from `APK\mobile_701` and install the resulting `app-release.apk`.

On first launch, allow the Bluetooth ("Nearby devices") permission when asked. If you enable the fuel-range overlay, you will also be asked for the "display over other apps" permission.

[Back to Table of Contents](#contents)

## 6. First-time setup

1. **Wire and flash** the ESP32 (sections 3 and 4).
2. **Key the bike ON.** The ESP32 powers up and starts reading the CAN bus. The `CAN` indicator turns green when valid bike data is arriving.
3. **Set the clock** (display build): tap the date/time and set it (section 8.3). This is used for log file names and timestamps.
4. **Fill the tank, then press Reset** (section 8.1). The fuel gauge is an estimate, so it must be calibrated at every fill-up.
5. **Pair the app:** open the Android app. It scans for a display named `Husky701-XXXXXX`. If more than one is nearby, open **Settings** (gear icon) and pick yours under "701 display to connect to". You should always select your specific ESP32 to connect to otherwise you risk connecting to another nearby ESP32. Start by letting it connect to any while your bike is the only one with the ESP32 on it in the area (within 200 feet or so). Then find which one it connected to and select that in the list. Once selected it will always look for only that ESP32. 
6. Confirm the app's top-left status reads `BLE: connected`.

[Back to Table of Contents](#contents)

## 7. Display screen reference

The 4.3" display and the default Android phone layout show the same layout by default. In the app, Settings also offers a tablet layout optimized for a 7-inch landscape screen, with round speed, RPM and coolant gauges. It retains the fuel, gear, economy, range, status and control functions below.

| Element | Location | Meaning |
|---|---|---|
| **Fuel bar** and `E 1/4 1/2 3/4 F` scale | Top left | Estimated fuel remaining as a percent of the 13 L usable capacity. The percent is shown inside the bar. |
| **FUEL: x.xx gal** | Top right | Estimated fuel remaining in US gallons. |
| **Reset** button | Top centre | Tap after filling the tank (section 8.1). |
| **Date / time** | Top right, under FUEL | Real-time clock (display build). Tap to set. |
| **TEMP: xx F** | Left, middle | Engine coolant temperature in °F. |
| **GEAR: n** | Right, middle | Current gear (`N` = neutral). |
| **RPM bar** and `xxxx RPM` | Centre | Engine speed. Bar colour: green below 8000, yellow 8000–9000, red above 9000. Scale ends at 10,000. |
| **ECON: x.x** | Lower left | Fuel economy in MPG. |
| **RANGE: xx mi** | Lower right | Estimated remaining range (fuel left × economy). Shows `--` until economy is known. |
| **STAND: UP / DOWN / --** | Bottom left (upper line) | Side stand. `DOWN` is red, `UP` is green, `--` means unknown. |
| **ABS: ON / OFF-Road** | Bottom left | ABS mode reported by the bike. See the note below. |
| **Off-road ABS** switch | Bottom centre | Requests off-road ABS mode (section 8.2). |
| **CAN** | Bottom right | Green = receiving bike CAN data. Yellow = no data. On the display build, tap it to see versions. |
| **BLE status (app only)** | Top left of the app | Search/connection state of the Bluetooth link. |

> **ABS note:** The display shows only **ABS: ON** or **ABS: OFF-Road**. When the rider switches ABS completely off with the button, the bike does not broadcast that state in a way the display can read, so it will still show ON (or OFF-Road). Always refer to the bike's factory ABS indicator to ensure ABS state.

> The Android app allows for selecting English or metric units.

In the tablet layout, the coolant gauge is on the left with a large **GEAR** readout (`N`, `1`–`6`) below it. The speed and RPM gauges sit side by side, with economy and range underneath them. The fuel bar, **Reset** and remaining fuel run along the top, and side stand, ABS, the off-road ABS switch and **CAN** run along the bottom. Speed reads 0–120 mph (0–200 km/h). The Android navigation bar stays visible.

The tablet coolant gauge is blue below 160 °F, green from 160 °F, yellow from 225 °F and red from 240 °F. The thresholds remain the same when metric units are selected. Speed uses the front wheel when available, otherwise OBD speed; `--` means speed is unavailable. Speed requires protocol 4 firmware. The speed and temperature gauges are supplementary and should not replace the motorcycle's factory instruments.

<img width="1024" height="600" alt="Screenshot_1798562950" src="https://github.com/user-attachments/assets/c60c40ba-213b-4b38-ac8a-6c3a0b32080d" />


[Back to Table of Contents](#contents)

## 8. Functions and settings

### 8.1 Fuel gauge, economy and range

The bike has no direct fuel-level signal on CAN, so the display **estimates** it:

- Tap **Reset** after every fill-up to set the tank to full (13 L).
- While you ride, the display subtracts the fuel the engine is using based on a simple speed-density engine model in the ESP32 (the data for the speed-density model is read over CAN using UDS).
- The consumed fuel and distance are saved to flash when the engine stops, so the estimate survives key-off and power loss.
- **ECON** and **RANGE** are derived from that fuel use and distance.

The distance estimate has several factors leading to uncertainty and error. This makes the MPG and range estimates also have error. I have found these estimates tend to be to the lower side (less MPG and range than actual). This is better than error the other way. 

Refuel the motorcycle and press **Reset** every time you refuel; otherwise the gauge will be inaccurate. Always fill the tank all the way full before clicking reset. On the Android app, the Reset button works the same way as long as it has an active BLE connection (BLE connected and green at the top, it is disabled while not connected).

Each successful reset from the Android app appends the pre-reset fuel economy and remaining fuel to `FuelResets.csv` in the shared Downloads folder. The CSV records UTC date/time, MPG, and US gallons regardless of the display unit setting. Android 9 and earlier ask for storage permission; if saving fails, the app displays a warning, but the fuel reset still takes effect. Resets on the physical display are not recorded by the app.

Starting with version 6 (1.2.0) of the Android app (and associated ESP32 firmware and BLE protocol) the user can add fuel to the remaining fuel. This is done by clicking the remaining fuel label (top right). An add fuel dialog appears where the user can select the amount to add to the tank. Once selected, click the add button. This is useful when you carry additional fuel that you add to the tank on the ride. It is best to run the fuel down more than the fuel can capacity you will add. For instance, if you have a 1 gallon gas can make sure there is more than 1 gallon of open volume in the tank (meaning the remaining fuel is less than 2.4 gallons) before adding the fuel. 

### 8.2 Off-road ABS

Toggle **Off-road ABS** to have the bike start in off-road ABS mode at the next key-on.

1. Turn the "Off-road ABS" switch **ON**. A message tells you the mode takes effect on the next key cycle.
2. Turn the ignition **OFF**, wait a few seconds, then key back **ON**.
3. The ABS indicator at the bottom left of the display should show **ABS: OFF-Road**.
4. To return to normal ABS, turn the "Off-road ABS" switch **OFF** and key-cycle again. When you key back ON the ABS indicator should now show ON.

The ABS module looks for this off-road mode request for a few seconds at startup. If it does not see the off-road mode request within a few seconds, the ABS will work normally (on-road mode) until key OFF. If the ABS does see the off-road mode request, it will switch to off-road mode and stay there until the next key cycle.

How it works and safety rules:

- The setting is saved on the ESP32 and is remembered.
- At key-on the display sends the off-road request on the CAN bus. It **only transmits while the bike is stopped**.
- It **will not transmit if another module (such as a Veridian cruise control or KTM ABS dongle) is already sending the request.** It listens first and stops immediately if another sender appears.
- It stops sending if the bike moves but the ABS mode will remain.
- The switch also works from the Android app (when connected). The display and app stay in sync.
- Always confirm ABS mode by observing the ABS light next to the motorcycle factory display. See the motorcycle owners manual for details. The motorcycle starts with the ABS light ON solid until you ride forward and the wheel speed sensors detect speed. Then the light turns OFF and stays OFF to indicate normal ABS mode (on-road mode). Off-road ABS mode is indicated by the light flashing slowly (a very brief flash once every 5 seconds). ABS OFF is indicated by the ABS light ON solid (no flashing) even after your ride forward.

ABS mode switching demo: [https://youtu.be/ZTQ_GDK-LSc](https://youtu.be/ZTQ_GDK-LSc)

### 8.3 Setting the date and time (ESP32 with display only)

Tap the date/time on the display. A **Set date & time** panel appears with +/− steppers for year, month, day, hour and minute. Tap **Set** to save to the real-time clock, or **Cancel**. An "Invalid date or time" message appears if the values are not a real date. The clock requires a coin cell backup battery installed on the board: it is needed to keep the ESP32 clock running while power is off, and the data logs depend on that clock for their timestamps and file names. Without the battery the clock must be set again after each power loss.

The Android app does not show the clock.



### 8.4 About / version information (ESP32 with display only)

Tap the **CAN** label (bottom right). The **About** dialog shows the firmware version and build, and the BLE protocol version. Tap the close button to dismiss.

[Back to Table of Contents](#contents)

## 9. Android app settings

Tap the **gear icon** at the top right to open **Settings**:

| Setting | Description |
|---|---|
| **Keep display ON while using** | Keeps the phone/tablet screen awake while the app is open. |
| **Show fuel range over other apps** | Shows a small floating fuel-range window while the app is in the background (for example while using navigation). Android will ask for the "display over other apps" permission the first time. |
| **Units** | Sets English or Metric units.|
| **Tablet dashboard (7-inch landscape)** | Selects the optional round-gauge tablet layout; off by default. The choice is remembered. |
| **About** | Opens a dialog listing the app version, the BLE protocol range the app supports, and, when connected, the display's firmware version, build (`43b` or `headless`) and BLE protocol version. |
| **701 display to connect to** | Choose **Any (first one found)** or a specific display (`Husky701-XXXXXX`, with address and signal strength). The choice is remembered. A saved display that is out of range is shown as "Not in range". |

Use this app as the only display for the **headless** build, and as the place to read its versions. The app works with all ESP32 variants (display or headless).

Tablet display option.
<img width="1024" height="600" alt="Screenshot_1798562950" src="https://github.com/user-attachments/assets/8be37cb7-9f1e-4ba7-92c6-a632cca5ea2d" />

Note: the tablet display option was designed around the Carpuride 702 Plus 7" motorcycle tablet. However, this user interface can be used on any Android device including phones. 

Video demonstration of Android app settings: [https://youtu.be/zHuzSz7Xirc](https://youtu.be/zHuzSz7Xirc)

[Back to Table of Contents](#contents)

## 10. Versions and compatibility

Three versions are tracked so the parts work together:

- **ESP32 Firmware version** (currently `1.2.0`), the same number for both builds, with a build tag of `43b` or `headless`.
- **BLE protocol version** (currently **4**), bumped whenever the Bluetooth interface changes. History is in [Docs/BLE_Protocol.md](Docs/BLE_Protocol.md). Both the ESP32 BLE server and the Android BLE client must support the same protocol to function properly.
- **Android App version** (currently `1.3.0+9`).

The current Android app accepts protocol versions 1 to 4. Older app versions that support only protocols 1–3 must be updated before using protocol 4 firmware. If the ESP32 firmware reports a protocol version the app does not support, update the app (or the firmware) so the versions are compatible. If you have issues you can check the **About** dialogs after updating either side.

[Back to Table of Contents](#contents)

## 11. SD card logging (ESP32 with display only)

If you are using the ESP32 with the display you can also capture data and error logs to a microSD card:

- On start, it looks for a card. If none is found **after about 8 seconds, SD logging is switched off until the next reboot**. The display and BLE keep working normally.
- With a card: CAN data files named `CANMMDDYYYY_HHMM.csv` (one per run, using the clock) and an `error.txt` log.
- **The coin cell battery is required** for both the ESP32 clock and the data logs. The logs get their timestamps and file names from the clock, so install the battery and set the clock first. Logging waits for a valid time.
- If you do not want data logging, simply leave the SD card out.
- If you insert a card later, reboot to enable logging.

This feature is primarily used for development and troubleshooting. The headless ESP32 has no SD card slot or data logging capability. 

[Back to Table of Contents](#contents)

## 12. Troubleshooting

| Symptom | Check |
|---|---|
| `CAN` stays yellow | Key is ON? CAN High/Low wired correctly and not swapped? ABS ECU working? Power and ground solid? Kill switch ON? |
| App says searching, never connects | Bluetooth on? Nearby-devices permission granted? ESP32 powered (key ON and kill switch in run)? Close other apps connected to the display (only one BLE client at a time). Is the ESP32 device powered (LED ON)?|
| Wrong display chosen | Settings → "701 display to connect to" → pick the right `Husky701-XXXXXX`. |
| Fuel gauge wrong | Press **Reset** only at a full tank. Re-fill and reset to recalibrate. |
| Off-road ABS does not engage | Turn the switch on, then key off, wait a few seconds, and then key back on. The bike must be stopped. If an ABS dongle or Veridian Cruise with ABS add-on is already sending the request, the display deliberately does not send; enable it through the other device instead. |
| ABS shows ON after switching ABS off with the button | Expected, see the ABS note in section 7. |
| No SD logs | Card inserted before power-up? Reboot with the card in. Clock set? |
| Time is wrong | Tap the date/time on the display and set it. |
| Version mismatch | Compare the app and display **About** dialogs. Update whichever is older. |

For more detail, see the [README](README.md), the [BLE protocol](Docs/BLE_Protocol.md) and the [changelog](changelog.md). Github repo is here: [https://github.com/jroal/701display](https://github.com/jroal/701display).

[Back to Table of Contents](#contents)

## 13. Disclaimer of Warranty and Limitation of Liability

IMPORTANT: READ BEFORE USING THIS HARDWARE, FIRMWARE, OR APPLICATION.

1. Provided "As-Is" Without Warranty

    The Husky Display project—including all hardware schematics, firmware binaries, source code, Android applications, and documentation—is provided strictly on an "AS IS" and "AS AVAILABLE" basis, without warranties or conditions of any kind, either express or implied. This includes, but is not limited to, implied warranties of merchantability, fitness for a particular purpose, accuracy, or non-infringement.

2. Informational Use Only & Primary Instrumentation

    - Not an OEM Replacement: This system is designed solely as an experimental, secondary telemetry aid and virtual fuel computer. It does NOT replace your motorcycle’s original factory instrumentation, speedometer, low-fuel warning light, or primary diagnostic displays.

    - Telemetry Accuracy: All calculated metrics—including but not limited to vehicle speed, engine RPM, remaining fuel volume, fuel consumption rates, estimated range, and gear selection—are approximations derived from empirical data and CAN bus telemetry. Do not rely on this product for critical navigation, speed limit compliance, or fuel management. Always monitor your motorcycle’s factory dash and physical fuel level.

3. Rider Responsibility & Traffic Safety

    - Safe Operation: The operator of the motorcycle assumes sole responsibility for safe riding, attention to road conditions, and adherence to all local traffic laws.

    - Distraction Hazard: Interacting with, configuring, or looking at display screens, phones, or handlebar mounts while riding can cause severe distraction, accidents, bodily injury, or death. Never adjust settings or attempt to operate the application while the motorcycle is in motion.

4. Vehicle Electrical & Engine Interfacing

    - User Assumption of Risk: Connecting third-party devices or custom T-harnesses to your motorcycle's diagnostic (OBD2/Euro 4/5) CAN bus carries inherent risks, including potential electrical short circuits, battery drain, ECU communication faults, or voiding of vehicle manufacturer warranties.

    - No Liability for Vehicle Damage: The developers, contributors, and copyright holders of this project shall not be held liable for any damage to your motorcycle, electronic control units (ECU), electrical harness, or connected peripherals resulting from the installation or use of this hardware or software.

5. Limitation of Liability

    To the maximum extent permitted by applicable law, in no event shall the authors, developers, or project contributors be liable for any direct, indirect, incidental, special, exemplary, punitive, or consequential damages (including, but not limited to, loss of use, personal injury, wrongful death, property damage, vehicle repair costs, or business interruption) however caused and on any theory of liability, whether in contract, strict liability, or tort (including negligence or otherwise) arising in any way out of the use of this product, even if advised of the possibility of such damage.

[Back to Table of Contents](#contents)
