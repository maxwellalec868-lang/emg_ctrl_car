# EMG-Controlled RC Car

Drive a small RC car with forearm muscle activity. Surface EMG is recorded by Backyard Brains
SpikerShields on an Arduino Uno, processed in MATLAB on a laptop, and sent as drive commands over a
2.4 GHz nRF24L01+ link to an STM32 Nucleo on the car.

ECE 6654 (Neuroengineering and Neurorobotics) final project.

```
Electrodes -> 2x SpikerShield + Uno --USB--> MATLAB (calibrate, control, map) --USB--> Nano ESP32 + nRF24 ~~2.4 GHz~~> nRF24 + Nucleo-F334R8 -> motor driver + steering servo
```

## How it works

1. **Acquisition (Uno):** two EMG channels on A0/A1, sampled at 1 kHz (10-bit ADC), streamed to the
   laptop over USB serial at 250000 baud.
2. **Processing (MATLAB):** per-user calibration (rest + contraction trials), then a controller
   (`control03b` by default: 250 ms RMS, thresholded and scaled between rest and contraction, then
   smoothed) turns each channel into a 0 to 1 activation. A mapping turns activations into a 1-byte
   command bitmask (`0x01` forward, `0x02` slow, `0x04` left, `0x08` right, `0x10` E-stop), sent every 50 ms.
3. **Transmitter (Nano ESP32):** forwards each byte from USB (115200 baud) over the nRF24L01+
   (channel 76, 250 kbps, address `"JOY01"`, auto-ACK). The Uno has no free SPI pins with the
   shields stacked, so the radio lives on a separate board.
4. **Car (Nucleo-F334R8):** a 50 ms control loop ramps motor speed (Hiwonder driver over I2C) and
   steering angle (servo PWM). If no packet arrives for 200 ms, the car stops.

In the experiment, `control03b` was used with a single-channel speed mapping: flexed = speed up,
relaxed = slow down, steering centred. Other mappings (go/brake, steering) are in
`matlab_ACQ_CA/mappings/`.

## Hardware

| Component | Model | Role |
|---|---|---|
| EMG front end | 2x Backyard Brains Heart & Brain SpikerShield (stacked) | Amplify and filter surface EMG, 2 channels (A0, A1) |
| EMG microcontroller | Arduino Uno | Sample EMG at 1 kHz, stream to laptop over USB |
| Electrodes | Surface electrodes on the forearm flexors | EMG pickup |
| Host PC | Laptop running MATLAB | Calibration, control algorithm, command mapping, live plots and E-stop |
| Radio bridge | Arduino Nano ESP32 | Relay command bytes from MATLAB (USB) to the nRF24 |
| Radio (TX and RX) | nRF24L01+ modules (car side: PA+LNA with external antenna*) | 2.4 GHz command link, ch 76, 250 kbps |
| Car controller | ST Nucleo-F334R8 (STM32F334R8) | Receive commands (SPI1), run 50 ms control loop and 200 ms failsafe |
| Motor driver | Hiwonder encoder motor driver | Closed-loop speed control of the drive motors, commanded over I2C1 (PB8/PB9) |
| Drive motors | 2x JGB37-520-type DC encoder gear motors* | Rear-wheel drive (speed capped at 30 of 30 driver units) |
| Steering | Hobby servo, 50 Hz PWM on PA0 (TIM2_CH1) | Ackermann steering, ±30° |
| Chassis | Ackermann-steering RC chassis | Car body |
| Power regulation | XL4015-type buck converter with voltage display* | Step battery voltage down for the electronics |
| Battery | TBD | Power for the car |

\* Identified from photos; model to be confirmed.

## Repository layout

| Folder | Contents |
|---|---|
| [`arduino_emg_acquisition/`](arduino_emg_acquisition/README.md) | Uno EMG sketch, Nano ESP32 radio sketches, link tests, wiring and flashing guide |
| [`matlab_ACQ_CA/`](matlab_ACQ_CA/README.md) | MATLAB acquisition, calibration, controllers, mappings and the live drive window |
| [`stm_car_proj/`](stm_car_proj/) | STM32CubeIDE project for the car: bare-metal GPIO/I2C/PWM drivers, nRF24 driver, demos |
| [`docs/`](docs/) | Design notes and open TODOs |

## Quick start

1. Flash the boards:
   - **Uno:** `arduino_emg_acquisition/full_2_channel_wireless_ctrl_alg`
   - **Nano ESP32:** `arduino_emg_acquisition/nrf_tx_drive`
   - **Nucleo:** build `stm_car_proj` in STM32CubeIDE (`main.c` calls `demo_full_PC_car_ctrl()`)
2. Plug the Uno and Nano into the laptop and close any Arduino Serial Monitors.
3. In MATLAB, from `matlab_ACQ_CA/`:
   ```matlab
   run_emg_car                    % list COM ports
   run_emg_car("COM5", "COM7")    % Uno port, then Nano port
   ```
4. Follow the menus: calibrate, pick a controller and mapping, do a dry run, then drive live.
   The E-STOP button (or spacebar) stops the car at any time.

Run the laptop on battery while electrodes are on a person.
