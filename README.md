# ENGO Bridge

A Connect IQ data field that shows Garmin running data in **ENGO 3** smart glasses, on watches the official app does not support. Developed and tested on a **Forerunner 645 Music**.

The watch connects directly to the glasses over Bluetooth using the open [ActiveLook](https://github.com/ActiveLook/Activelook-API-Documentation) protocol. No phone is needed.

## Screens

- **Free run**: heart rate zone gauge, heart rate, distance, average pace.
- **Structured workout** (Garmin Connect):
  - announcement of each step (type, duration or distance, target);
  - warm-up and steps without a target: time left, heart rate zones, pace, heart rate;
  - intervals with a pace target: gauge with the target range in the middle and a cursor, pace coloured against the target;
  - recovery, with the next step;
  - countdown over the last 5 seconds;
  - end screen with the time spent on target.

Each screen shows the glasses battery and the time at the top. On the watch, the field shows the pace, or the connection status until the glasses are connected.

The text shown on the glasses and the watch is in French.

## Installation

1. Install VS Code, the **Monkey C** extension and the Connect IQ SDK with the Forerunner 645 Music device (through the SDK Manager).
2. Generate a key: `Monkey C: Generate a Developer Key`.
3. Build: `Monkey C: Build for Device` → **fr645m**.
4. Copy the `.prg` file to `GARMIN/APPS/` on the watch over USB (OpenMTP or MacDroid on a Mac).
5. Add the **ENGO Bridge** field to a data screen of the Run activity.
6. Close the engo Companion app (the glasses accept only one connection), switch the glasses on and start the activity.

The simulator checks the build and the memory use (64 KB limit for a data field on the 645 Music), but it cannot connect to the glasses or play workouts.

## Watch status

| Status | Meaning |
|---|---|
| Profil | Registering the Bluetooth services |
| Rech N | Searching for the glasses (N = Bluetooth advertisements received) |
| Connexion | Glasses found, connecting |
| Reconnexion | Link lost, retrying automatically |
| Err … | Bluetooth error |

## Code

| File | Role |
|---|---|
| `EngoBridgeView.mc` | Data field, called every second |
| `EngoLink.mc` | Bluetooth connection, frame sending, glasses battery |
| `HudScreen.mc` | Glasses screens and display settings (constants at the top of the file) |
| `ActiveLook.mc` | ActiveLook command encoding |
| `Workout.mc` | Reading the current workout step |
| `Fmt.mc` | Value formatting |

To stay smooth, a screen is drawn in full only when the screen or the step changes. After that, only the values that changed are sent, about 120 bytes per second.

## Known limitations

- The Garmin API gives neither the total number of repetitions nor the step number: the repetition is shown as "#2".
- If the field restarts during a step, the step countdown starts again from the full duration.
- Only pace targets are supported (not heart rate or cadence targets).
