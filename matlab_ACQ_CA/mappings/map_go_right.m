function [cmd, state] = map_go_right(values, settings, state, KEY)
%MAP_GO_RIGHT  A0 = go (relaxed = slow down), A1 = steer right (relaxed = back to straight).
%   [cmd, state] = map_go_right(values, settings, state, KEY)   (signature: see map_go_brake.m)
%
%   Channel 1 (A0): active = FWD (speed up), relaxed = SLOW (slow down to 0). The car never cruises.
%   Channel 2 (A1): active = RIGHT (wheels turn further right), relaxed = no steering bit, so the
%                   STM32 eases the wheels back to centre. There is no left turn in this mapping.
%   Both active = FWD+RIGHT: the STM32 handles speed and steering bits independently.
%
%   Car behaviour (STM32 demo_full_PC_car_ctrl): SLOW takes full speed to 0 in about 0.75 s.

a0 = values(1) > settings.level;
a1 = values(2) > settings.level;

if a0
    cmd = KEY.FWD;
else
    cmd = KEY.SLOW;
end
if a1
    cmd = bitor(cmd, KEY.RIGHT);
end
cmd = uint8(cmd);
end
