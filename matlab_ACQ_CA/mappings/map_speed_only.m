function [cmd, state] = map_speed_only(values, settings, state, KEY)
%MAP_SPEED_ONLY  One muscle: flexed = speed up (FWD), relaxed = slow down to 0 (SLOW). No steering.
%   [cmd, state] = map_speed_only(values, settings, state, KEY)   (signature: see map_go_brake.m)
%
%   For one-channel mode: choose "channel 1 only" or "channel 2 only" when run_emg_car starts. The
%   drive loop then sets settings.channel to that channel. The other channel is ignored.
%     values(settings.channel) > Activation level -> FWD
%     otherwise                                   -> SLOW
%   No LEFT/RIGHT bits are ever sent, so the wheels stay straight.
%
%   Car behaviour (STM32 demo_full_PC_car_ctrl): FWD held = speed up to the speed limit in about
%   1.5 s; SLOW = slow down to 0 in about 0.75 s. E-STOP (button / spacebar) still stops at once.

ch = settings.channel;
if values(ch) > settings.level
    cmd = uint8(KEY.FWD);
else
    cmd = uint8(KEY.SLOW);
end
end
