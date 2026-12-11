# matlab_ACQ_CA: EMG acquisition, calibration and control (MATLAB)

The MATLAB side of the EMG car. It reads two EMG channels from the Uno, calibrates the user, runs
one of Kirby's control algorithms, turns its output into a drive command, and sends that to the Nano,
which radios it to the car.

```
Uno (A0, A1) --USB--> parse -> volts -> Kirby's controller (0..1 per channel) -> mapping -> 1 byte --USB--> Nano --nRF--> STM32
```

## Quick start

1. Flash the boards (see `docs/uno_spikershield_nrf_plan.md`):
   - **Uno:** `arduino_emg_acquisition/full_2_channel_wireless_ctrl_alg`. Reads channel 1 on **A0**
     and channel 2 on **A1**, matching the shields' channel-select jumpers (back on A0/A1 since
     2026-12-08). Calibrations saved while the Uno read A2/A3 (2026-12-03 to 2026-12-08) will not match,
     so recalibrate.
   - **Nano:** `arduino_emg_acquisition/nrf_tx_drive`
   - **STM32:** `demo_full_PC_car_ctrl()`
2. Plug both boards into the laptop. **Close every Arduino Serial Monitor.** Run the laptop on
   battery while electrodes are on someone.
3. In MATLAB:
   ```matlab
   cd('...\emg_car_repo\matlab_ACQ_CA')
   run_emg_car                    % lists the COM ports
   run_emg_car("COM5", "COM7")    % Uno port first, then Nano port
   ```
4. Follow the menus in the Command Window:
   1. **View live signals?** Optional; checks the electrode hookup.
   2. **Channels in use:** press Enter for both. Or pick channel 1 only / channel 2 only for
      one-muscle speed control (see "One-channel speed control" below).
   3. **Calibration:**
      - 1 = new, which records 5 s of rest, then N × (2 s contract, 2 s relax) per channel in use,
        shows the review plots and lets you redo channels.
      - 2 = load a saved one.
      - 3 = revise a saved one.
   4. **Controller** and **mapping**: press Enter for the defaults.
   5. **Drive LIVE?** Answer `n` first for a **dry run**: everything runs and is plotted, but only
      E-STOP is sent.
   6. Close the drive window to stop. Then choose: drive again, change controller or mapping,
      recalibrate (this also lets you change the channels in use), view signals, or quit.

### The drive window
- **Top plot:** raw EMG in volts, last 5 s.
- **Middle plot:** controller output (0–1) per channel, plus the dashed **activation level** line.
  The title shows what the mapping wants to send.
- **Sliders:** Kirby's per-channel **Sensitivity**, **Speed** and **Baseline** (only the ones the
  selected controller uses are enabled), plus the mapping's **Activation level**.
- **E-STOP button or spacebar:** stops the car and keeps it stopped until **RESUME** is clicked.
  **LIVE mode starts stopped:** click RESUME to drive.
- The car also stops on its own if the Uno stops sending data (0.25 s), if MATLAB stops sending
  (200 ms, the STM32 failsafe), and when you close the window or press Ctrl+C.
- At the end of each drive, the Command Window prints the longest gap between commands. Over ~150 ms
  means this laptop draws too slowly; see "Tuning" below.

## Files

| File | What it is | From Kirby's code |
|---|---|---|
| `run_emg_car.m` | **Start here.** Opens both ports once, runs the menus, sends E-STOP on any exit | Replaces running sections 0A–2 by hand |
| `emg_calibrate.m` | New, load or revise calibration; review plots; save to `saved_data/` | Sections 1A + 1B |
| `compute_calibration_channel.m` | Per-channel calibration math: threshold, rest RMS, contraction RMS, SNR | `recalculateCalibrationChannel` (unchanged; tested identical) |
| `capture_emg.m` | Record N seconds with a live plot | `captureDualEMG` |
| `live_emg_plot.m` | The live EMG plot used while recording and viewing | Plot setup from 0B/1A/1B |
| `counts_to_volts.m` | `counts/1023*5 - 2.5` | The conversion used everywhere in his code |
| `emg_ctrl_bridge.m` | The live drive loop and drive window | Section 2, plus sending to the car |
| `run_controller.m` | Calls any controller with the same inputs | The controller call in Section 2 |
| `mappings/*.m` | Controller output → drive command (see below) | New |
| `parse_emg_chunk.m` | Parses the Uno's serial text | Replaces his `strsplit`/`sscanf` loop |
| `kirby_matlab_code/` | **Kirby's original code, unchanged.** The controllers are called from here | |
| `control03b_car.m` | Partner's continuous-control controller, copied unchanged from `continuous_matlab_code/` | New |
| `continuous_matlab_code/` | **Partner's continuous-control package, unchanged, for reference only** (see below) | |
| `test_map_continuous.m` | Offline test of `map_continuous` and `control03b_car` (no boards needed) | New |
| `test_map_speed_only.m` | Offline test of `map_speed_only` (no boards needed) | New |
| `saved_data/` | Calibration `.mat` files (not in git: they are recordings of a person) | Same format as his `saved_data` |
| `car_trials/` | Session logs, one `.mat` per drive (not in git, same reason) | New |

`continuous_matlab_code/` is not on the MATLAB path and is not used when driving. It was written for
the old one-board setup (commands sent back to the Uno), so its `emg_car_live.m` cannot drive the
current Uno + Nano setup, and its `run_emg_car.m` has the same name as ours. Its controller
(`control03b_car`) and command scheme (`map_continuous`) are what run here.

Calibration files are interchangeable with Kirby's: same `calibration` struct, same `.mat` format.

## Controllers

| Name | What it does | Sliders used |
|---|---|---|
| `control03b` (default) | Kirby's. Smoothed proportional: 250 ms RMS → 0 below threshold, else scaled between rest and contraction RMS → smoothed per channel | Sensitivity, Speed, Baseline |
| `control01` | Kirby's. Proportional, no smoothing | none |
| `control04` | Kirby's. Binary: 1 when RMS > threshold × Sensitivity | Sensitivity |
| `control03b_car` | Partner's reconstruction of control03b for continuous control. Same steps, but Baseline is applied before smoothing instead of after | Sensitivity, Speed (= its alpha), Baseline |

`control03b_car` notes:
- The partner's version subtracted a measured resting DC offset. Ours doesn't, because the
  calibration (`compute_calibration_channel.m`) doesn't either: calibration and control must use the
  same volts. Existing saved calibrations work unchanged.
- The partner's alpha was per 50 ms. Here it runs every 20 ms like the others, so their 0.25 per
  50 ms ≈ Speed 0.11 (the default 0.10 is close).

Not offered: `control02` and `control03`. Each keeps one memory shared by both channels, so with two
muscles each channel corrupts the other. `control03b` is the per-channel version of `control03`.
`control02` could be fixed the same way if the team wants it.

Controllers run every 20 ms, the rate Kirby's loop ran them at. That matters for control03b, whose
smoothing is per call.

## Mappings (controller output → car)

The car takes on/off bits: FWD (speeds up while held, cruises when released), SLOW (slows to 0),
LEFT/RIGHT (steers while held, re-centres when released) and E-STOP. A channel counts as **active**
when its controller output is above the **Activation level** slider.

| File | A0 (Channel 1) | A1 (Channel 2) | Both |
|---|---|---|---|
| `map_go_brake` (default) | FWD | SLOW | SLOW (brake wins) |
| `map_prop_go_brake` | FWD on a share of ticks = output (0.5 → half-rate acceleration) | SLOW, same idea | SLOW |
| `map_steer` | LEFT | RIGHT | FWD (no EMG brake: use E-STOP) |
| `map_go_right` | FWD; relaxed = SLOW (no cruise) | RIGHT; relaxed = back to centre (no left turn) | FWD+RIGHT |
| `map_go_left_right` | FWD; relaxed = SLOW (no cruise) | medium = LEFT (after 250 ms), strong = RIGHT; relaxed = back to centre | FWD + steering |

`map_go_left_right` uses a second slider, **Right-turn level** (magenta dashed line; disabled for the
other mappings). Channel 2 at or above it turns right at once; between the Activation level and the
Right-turn level for 250 ms turns left. The direction holds until Channel 2 relaxes, so relaxing from
a right turn never flicks left: relax and flex again to change direction. If strong flexes start a
left turn, raise Channel 2's Speed slider. Needs `control03b` or `control01` (`control04` is on/off,
so it can only turn right).

`map_continuous` is the partner's continuous-control scheme:

| | A0 only | A1 only | Both | Neither |
|---|---|---|---|---|
| Armed | FWD+LEFT | FWD+RIGHT | FWD (steering cancels) | FWD |
| Not armed | E-STOP | E-STOP | E-STOP | E-STOP |

- The car keeps speeding up to the STM32's speed limit and holds it there. There is no EMG brake:
  stop with E-STOP.
- **Hysteresis:** a channel turns on at the Activation level and off below Activation level − 0.10.
  Set the slider to **0.25** to match the partner (on 0.25, off 0.15).
- **Arming:** a drive starts disarmed and arms only once both channels are relaxed (at or below the
  off level). After any E-STOP or loss of EMG data it disarms, so after RESUME the car won't move
  until both muscles relax.
- Works with any controller; `control03b_car` is the partner's pairing.

## One-channel speed control

For driving with one muscle: flexed = speed up, relaxed = slow down to 0, no steering.

1. At **Channels in use**, pick **2 - channel 1 only (A0)** or **3 - channel 2 only (A1)**.
2. **Calibration** records rest, then contractions for that channel only. The review offers
   "Redo Channel N" or "Accept and Save". A saved two-channel calibration also works: only that
   channel's values are used. A one-channel file keeps NaN for the other channel, so Kirby's
   original script won't load it, and it can't be used later for both channels.
3. **Mapping:** the menu then offers only `map_speed_only`. Every controller works.

| File | Channel in use | Other channel |
|---|---|---|
| `map_speed_only` | Above the Activation level = FWD (speed up to the STM32 limit in about 1.5 s); below = SLOW (down to 0 in about 0.75 s) | Ignored |

In the drive window, the other channel's controller trace and sliders are off. Its raw EMG is still
plotted, which helps spot hookup problems. E-STOP (button / spacebar) still stops at once.

## Session logs

Each drive saves `car_trials/<SUBJECT>_T<drive #>_<date_time>.mat` when the window closes (or on an
error; not on Ctrl+C), and prints the path. Set `SUBJECT` at the top of `run_emg_car.m`. To turn
logging off, set `LOG_SESSIONS = false` at the top of `emg_ctrl_bridge.m`.

| Variable | Contents |
|---|---|
| `raw_adc` | N × 2 raw ADC counts (A0, A1), every sample received |
| `host_time` | N × 1 seconds since the drive started, when each sample's chunk arrived (not ADC time) |
| `cmdLog`, `columns` | One row per command sent (every 50 ms): time, controller outputs, slider values, the mapping's command, the byte actually sent, E-STOP latched, no-data |
| `calibration`, `controller`, `mapping`, `dryRun` | What the drive used |
| `subject`, `trial`, `channels`, `duration_s`, `maxGap`, `errReport` | Session info. `channels` is `[1 2]`, `1` or `2`. `errReport` is empty unless the drive ended in an error |

## Swapping and adding

- **Order and defaults:** edit the two lists at the top of `run_emg_car.m`. The first entry is the
  default.
  ```matlab
  CONTROLLERS = ["control03b", "control01", "control04", "control03b_car"];
  MAPPINGS    = ["map_go_brake", "map_prop_go_brake", "map_steer", "map_go_right", "map_go_left_right", ...
                 "map_continuous"];
  MAPPINGS_ONE = "map_speed_only";     % offered when only one channel is in use
  ```
- **New mapping:** copy `mappings/map_go_brake.m` to `mappings/map_mine.m`, keep the same inputs and
  outputs `[cmd, state] = map_mine(values, settings, state, KEY)`, and add `"map_mine"` to `MAPPINGS`.
- **New controller:** put the file in `kirby_matlab_code/`, add a `case` in `run_controller.m`, and add
  its name to `CONTROLLERS`. If it keeps `persistent` memory, it must keep it per channel and also be
  listed in `KNOWN` in `run_controller.m` so it is reset at the start of each drive.

## Tuning

- **Slider start values:** `SENSITIVITY_START`, `SPEED_START`, `BASELINE_START` and `LEVEL_START` at
  the top of `emg_ctrl_bridge.m`.
- **Slow laptop** (the printed command gap is over ~150 ms): redraw less often. Change `PLOT_PERIOD_S`
  at the top of `emg_ctrl_bridge.m` from 0.1 to 0.25.
- **Recording protocol** (5 s rest, 2 s contract and relax): `new_calibration` and
  `record_contractions` in `emg_calibrate.m`.

## Tested (without hardware)

The following were checked in MATLAB R2026a with simulated Uno and Nano boards, which stream
synthetic EMG in real time and record every byte sent:
- Code Analyzer: 0 messages on every file.
- Calibration math identical to Kirby's original function.
- Controllers through `run_controller` identical to calling them directly.
- All three mappings.
- Full drive sessions:
  - Dry run sends only E-STOP; LIVE starts stopped until RESUME.
  - A0 burst → FWD, A1 burst → SLOW, steer mapping LEFT/RIGHT/FWD, proportional mapping in between.
  - E-STOP button, auto-stop when the Uno goes quiet, and E-STOP ×5 on close.
  - Commands about every 50 ms.
- Continuous control and session logs (simulated Uno and Nano, R2026a):
  - `test_map_continuous.m` passes. Kirby's three controllers give identical outputs through the
    updated `run_controller.m`.
  - `control03b_car` + `map_continuous`: FWD once relaxed, FWD+LEFT on an A0 burst, FWD+RIGHT on A1,
    FWD with both. `map_go_brake` still FWD on A0, SLOW on A1.
  - The log file's `sent_byte` column matches every byte written to the Nano. E-STOP ×5 on close.

Still to do on the real hardware: calibration prompts and dialogs, slider and button feel, and
drawing speed on your laptop.
