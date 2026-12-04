# MATLAB → Alec's EMG car

## 1. Existing firmware (unchanged)

Use the Uno with two stacked SpikerShields (A0 and A1) and Alec's radio wiring. Flash the existing `arduino_emg_acquisition/full_2_channel_wireless_ctrl_alg/full_2_channel_wireless_ctrl_alg.ino`, not the keyboard-only transmitter sketch. Keep the STM32 running `demo_full_PC_car_ctrl()` in `stm_car_proj/Demos/full_drive_demo.c` (already selected in `Core/Src/main.c`).

Repository: https://github.com/maxwellalec868-lang/emg_ctrl_car

The Uno sends two 4-digit ASCII ADC counts per sample at 1 kHz and 250000 baud. MATLAB replies on that **same port** with one raw uint8 byte every ~50 ms. Do not run the Python EMG bridge, Serial Monitor, or another reader simultaneously. Use desktop MATLAB (not MATLAB Online). No second Arduino serial port is needed.

## 2. MATLAB

1. Extract all files into one MATLAB current folder. Run `test_emg_car.m` (offline checks; no serial port).
2. Open `run_emg_car.m`. Run section 0A after editing `emgPort` to the correct port (`serialportlist("available")`).
3. Optional: run 0B to inspect both channels. Close the plot before calibration.
4. Run 1A to obtain a fresh calibration. Choose 3–5 contractions per muscle; use repeatable comfortable contractions. A new calibration is required because we now subtract the measured resting DC offset rather than only assuming the shield midpoint. Section 1B is optional for revising a saved calibration; recalibrate rest if electrodes have moved. Accept only clean contractions with clear independent activation on each channel.
5. Run section 2. Default `cfg.dryRun=true` always transmits STOP (0x10), while displaying intended commands. Set subject/trial in this section if logging study data. ARM in the window only when both muscles are relaxed. Verify both muscles separately, release, and co-contraction.
6. Only after electrical and bench safety checks, set `cfg.dryRun=false` and run section 2 again; confirm ENABLE. Begin with wheels off the ground and low STM32 speed cap. Keep a physical motor-power cutoff accessible. Stop with Space while the figure has focus, STOP button, or closing the window. A physical emergency stop remains necessary. The STM32's existing radio timeout is 200 ms; the MATLAB stale-sample check is 100 ms and disarms on a detected host stall or reported ring-buffer overflow. It is not a certified safety system.

For human-connected tests use a lab-approved isolated/battery-powered acquisition arrangement. Do not assume ordinary USB-connected Arduino/shields are medically isolated. Verify shield stacking, ADC reference, independent channels, absence of clipping, radio pin/power compatibility and end-to-end response on the bench first.

## 3. Command map (when armed)

| Muscle state | Requested byte | STM32 action |
|---|---:|---|
| Neither | 0x01 | Forward ramp / straight |
| Left only | 0x05 | Forward + incremental left |
| Right only | 0x09 | Forward + incremental right |
| Both | 0x01 | Forward; steering returns toward center (no disarm) |
| Not armed / invalid data | 0x10 | Emergency stop |

Co-contraction cancels left/right steering, exactly like neither muscle active. Steering returns gradually toward center under the existing STM32 controller. Manual stop, dry-run protection, stale-data checks and receiver timeout are unchanged. A0=left and A1=right by default. Set `cfg.channelOrder=[2 1]` after `cfg=emg_car_config()` in section 2 to reverse them. The car's existing speed and steering ramp logic remains unchanged. The forward bit is a speed-increment command, not a physical velocity in m/s. For the learning comparison, match the keyboard speed cap and acceleration behavior (e.g. W held during driving) and freeze all decoder settings before trials.

## 4. Controller

The provided `control03b_car.m` reconstructs the earlier RMS/normalization/smoothing controller; your actual `control03b.m` was not included in the supplied code. The reconstruction is NOT asserted to reproduce its slider mathematics. Default 250 ms trailing RMS, calibrated threshold, resting-to-contraction RMS normalization, exponential smoothing (alpha=0.25 per 50 ms decision), and normalized hysteresis thresholds 0.25/0.15. Adjust in `emg_car_config.m` or override after calling it. Settings stay fixed for a run rather than allowing live sliders. If the original function is available, place it in this folder and opt in with `cfg.useOriginal=true`; the original's buffer assumptions still need verification. Proportional values are converted to binary commands so steering magnitude remains duration-based on the car.

## 5. Data and limitations

The MATLAB session saves `car_trials/*.mat`: raw ADC counts in A0/A1 order, host arrival times, RMS, normalized control outputs, requested and transmitted command bytes, configuration, calibration, and serial status. Host arrival times are NOT ADC timestamps; unchanged Uno firmware has no sample counter. These logs do not measure actual car position or actual wheel angle; record course completion/trajectory separately. This package does not change the analog bandwidth or solve aliasing, crosstalk, electrode disconnection detection, or radio failure beyond the existing receiver timeout. Run on real hardware only after lab checks.

Files: `run_emg_car.m`, `emg_car_live.m`, `emg_car_config.m`, `control03b_car.m`, `emg_car_command.m`, `test_emg_car.m`. Static review only in this environment; MATLAB and the physical car were not available for execution.
