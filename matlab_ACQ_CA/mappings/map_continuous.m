function [cmd, state] = map_continuous(values, settings, state, KEY)
%MAP_CONTINUOUS  Always drive forward; A0 alone = steer left, A1 alone = steer right.
%   [cmd, state] = map_continuous(values, settings, state, KEY)   (signature: see map_go_brake.m)
%
%   The partner's "continuous control" command scheme (continuous_matlab_code/emg_car_command.m),
%   ported to the mapping interface.
%
%   Armed:
%     neither active -> FWD          both active -> FWD (co-contraction cancels steering)
%     A0 only        -> FWD+LEFT     A1 only     -> FWD+RIGHT
%   Disarmed -> E-STOP. A drive session starts disarmed. It arms on the first tick where both
%   channels are at or below the off level (both muscles relaxed), so the car never starts moving
%   while a muscle is already flexed. It disarms again whenever the bridge is stopped
%   (settings.stopped: E-STOP latched or no EMG data), so after RESUME you must relax first.
%
%   Hysteresis: a channel turns on at settings.level (the Activation level slider) and only turns
%   off again below level - HYSTERESIS. The partner used on 0.25 / off 0.15: set the slider to 0.25.
%
%   Car behaviour (STM32 demo_full_PC_car_ctrl): FWD every tick ramps the speed up to the STM32's
%   speed limit and holds it there. LEFT/RIGHT turn the wheels further while held; with no steering
%   bit they ease back to centre. There is no EMG brake: stop with the E-STOP button / spacebar.

HYSTERESIS = 0.10;   % off level = activation level - this

if ~isfield(state, 'armed')
    state.armed = false;
    state.active = [false false];
end
on = settings.level;
off = max(0, on - HYSTERESIS);

state.active = (values >= on) | (state.active & values > off);

if isfield(settings, 'stopped') && settings.stopped
    state.armed = false;
elseif ~state.armed && all(values <= off)
    state.armed = true;
    state.active = [false false];
end

if ~state.armed
    cmd = uint8(KEY.ESTOP);
    return
end
cmd = KEY.FWD;
if state.active(1) && ~state.active(2)
    cmd = bitor(cmd, KEY.LEFT);
elseif state.active(2) && ~state.active(1)
    cmd = bitor(cmd, KEY.RIGHT);
end
cmd = uint8(cmd);
end
