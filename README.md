# Project Overview

This page has been replaced with this one: [https://jroal.github.io/701display/](https://jroal.github.io/701display/)

This project uses an ESP32-S3 4.3inch Capacitive Touch LCD Development Board Type B with Case 800×480 Solution IPS Display with 2.4GHz WiFi and BLE 5 Support,32-bit LX7 Dual-core Processor as a secondary display for a Husqvarna 701 Enduro (Euro 4) motorcycle. Mine is a 2023 USA version. **The main feature of this project is the virtual fuel gauge, fuel economy, and fuel range display**. This display adds a gear indicator, RPM bar graph and display, engine coolant temperature, fuel range and fuel economy. It estimates remaining fuel by a manual reset at fill-up and then subtracting off the fuel consumed by the engine which it reads from CAN using UDS. 

<img width="798" height="477" alt="image" src="https://github.com/user-attachments/assets/3367fc76-76ad-4862-9556-7ac19bd87313" />

There is also a tablet display option, optimized for the Carpuride 702 Plus 7" display.

<img width="1024" height="600" alt="Screenshot_1798562950" src="https://github.com/user-attachments/assets/62a6ea08-744e-4480-b771-136f56c109cf" />


See the owners manual here [https://jroal.github.io/701display/OWNERS_MANUAL](https://jroal.github.io/701display/OWNERS_MANUAL)

## CAN Hardware

I used this hardware: [https://docs.waveshare.com/ESP32-S3-Touch-LCD-4.3B](https://docs.waveshare.com/ESP32-S3-Touch-LCD-4.3B) to get started. However, longer term this project will likely go to headless hardware and use mobile apps for the display. New display features will be added to the Android app and may not be added to the ESP32 display features.

I used Visual Studio Code for an IDE: [https://code.visualstudio.com/](https://code.visualstudio.com/) 

More documentation in this blog post: [https://jimroal.blogspot.com/2026/10/husqvarna-701-can-touch-display.html](https://jimroal.blogspot.com/2026/10/husqvarna-701-can-touch-display.html) 

I made a T harness with a plug and socket for the Euro 4 motorcycle OBD port. This allows other devices such as Veridian cruise control or an OBD scan tool to still be connected. I use power, ground, and the CAN wires to connect to the ESP32 hardware. The ESP32 reads CAN data that is used by the display. It requires data from both the engine ECU and the ABS ECU. This system will not work without the ABS ECU operating properly. The image below shows the Euro 4 OBD port on the motorcycle, looking in at the face of the connector.

<img width="986" height="736" alt="HuskyOBDFace" src="https://github.com/user-attachments/assets/7b9ec2c9-35ec-4e07-a771-2fb836d68805" />

I used 5-pin ebike connectors at the display end of the wiring harness so I could remove the display without removing the wire harness.

You can run the ESP32 installer here: [https://jroal.github.io/701display/installer.html](https://jroal.github.io/701display/installer.html) 

### Firmware builds

- `waveshare_esp32s3_43b` builds the existing ESP32-S3 display hardware ( [https://docs.waveshare.com/ESP32-S3-Touch-LCD-4.3B](https://docs.waveshare.com/ESP32-S3-Touch-LCD-4.3B) ).
- `waveshare_esp32s3_rs485_can` builds the headless [Waveshare ESP32-S3-RS485-CAN](https://www.waveshare.com/esp32-s3-rs485-can.htm?sku=32154) board. It keeps CAN telemetry, BLE, fuel estimation, and flash persistence, but does not initialize the display, touch controller, I2C RTC, or SD logging. PlatformIO auto-detects its serial port.

In VS Code, run **Terminal → Run Task → Build Headless Hardware** to build the headless variant, or **Upload Headless Hardware** to flash it.

## Android Display Application

I struggled to find a single robust display that had CAN for this project. It was going to require a custom device and without committed volumes this was not a viable option. I decided to make an Android application for the display since there are already robust motorcycle tablets available on the market ([Carpuride Plus series](https://carpuride.com/collections/motorcycle-plus-series-app-enabled), Topnavi, [HugeRock](https://hugerockglobal.com/), etc.). The Android tablet or phone must have the Google Play Store on it so this app can be installed. If it does not have the Google Play Store, it would need to allow side-loading the app. This way the display becomes an app on that already existing hardware. The ESP32 BLE server broadcasts the data at 20Hz which is plenty fast for a display update. I included the Android (and placeholders for Linux and iOS) app in this same repo so I could easily manage interface changes. The app is in the APK subfolder of this repo.

The app also has an optional dashboard for 7" landscape tablets, enabled in its Settings, with round speed, RPM and coolant temperature gauges and a large gear indicator. Vehicle speed requires ESP32 firmware 1.2.0 or later. See the [owners manual](https://jroal.github.io/701display/OWNERS_MANUAL) for details.

Google Play Store Listing: [https://play.google.com/store/apps/details?id=com.jroal.mobile_701_display](https://play.google.com/store/apps/details?id=com.jroal.mobile_701_display) 


# Questionms & Answers

<details>
<summary><strong>Is the Android app Android Auto compatible?</strong></summary>

No. Google strictly blocks custom live-gauge dashboards from the Play Store—meaning an official Play Store release is limited to host-rendered, refresh-throttled templates (such as GridTemplate or PaneTemplate), while custom 20 Hz gauges require Android Auto Developer Mode ("Unknown sources") and sideloading.
</details>

<details>
<summary><strong>Does this keep the offroad ABS “on” through key cycles or do you have to do it every time?</strong></summary>

Yes! It retains your off-road ABS selection through power cycles. Keep in mind that you must select the ABS mode (ON, or off-road), then key OFF, wait until the bike powers down (a few seconds), then when you key back ON the new mode is initiated. Once you engage off-road mode in the prior key cycle, if will power up in your off-road mode until you change your selection and key OFF again. 
</details>

<details>
<summary><strong>IIs there an iOS app?</strong></summary>

No. There are no iOS motorcycle tablets I am aware of. It is also a bad idea to mount your main phone to the handlebars as it damages the OIS in the camera not to mention risk of damage to your phone when riding. Better to get an inexpensive Android phone for this and keep your main phone safe. I tested this on an ancient Moto Z2 Play phone from 2017 and it worked great. If you have an old iPhone and wanted to use it for this and iOS app could be created. I don't develop in iOS and I don't own any Apple products to develop and test with. The project is open source and I did develop the Android app using Flutter so making an iOS app should be fairly easy and heavily leverage the work already done. Source repo: [https://github.com/jroal/701display](https://github.com/jroal/701display)
</details>

<details>
<summary><strong>Can it be switched to Metric?</strong></summary>

Yes. Click the gear icon top right and switch between English and Metric.
</details>

<details>
<summary><strong>Will it work on the 701 Long Range?</strong></summary>

Somewhat. The fuel remaining will be wrong. If this becomes a desire, I could fairly easily facilitate that. If you want this, add an issue to the issues list: [https://github.com/jroal/701display/issues](https://github.com/jroal/701display/issues)
</details>

<details>
<summary><strong>Will it still work on a modified engine?</strong></summary>

Not well. It depends on a speed-density model based on the stock engine. Today the VE map is embedded in the code. I have considered supporting alternate VE maps in the future if this is needed.
</details>

<details>
<summary><strong>How accurate it the fuel quantity and economy?</strong></summary>

In my testing on a stock 2023 US 701 Enduro it is about 4% towards the pessimistic side (meaning is estimates about 4% more fuel consumption than actual. I considered adjusting the VE maps to make it more accurate but it is likely better this way. 4% is much better than a fuel level gauge and this gives quantity (which is what you really want) versus just level from a fuel level gauge.
</details>

# DISCLAIMER OF WARRANTY & LIMITATION OF LIABILITY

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

    - User Assumption of Risk: Connecting third-party devices or custom T-harnesses to your motorcycle's diagnostic (OBD2/Euro 5) CAN bus carries inherent risks, including potential electrical short circuits, battery drain, ECU communication faults, or voiding of vehicle manufacturer warranties.

    - No Liability for Vehicle Damage: The developers, contributors, and copyright holders of this project shall not be held liable for any damage to your motorcycle, electronic control units (ECU), electrical harness, or connected peripherals resulting from the installation or use of this hardware or software.

5. Limitation of Liability

    To the maximum extent permitted by applicable law, in no event shall the authors, developers, or project contributors be liable for any direct, indirect, incidental, special, exemplary, punitive, or consequential damages (including, but not limited to, loss of use, personal injury, wrongful death, property damage, vehicle repair costs, or business interruption) however caused and on any theory of liability, whether in contract, strict liability, or tort (including negligence or otherwise) arising in any way out of the use of this product, even if advised of the possibility of such damage.

