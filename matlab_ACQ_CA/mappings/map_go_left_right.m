function [cmd, state] = map_go_left_right(values, settings, state, KEY)
%MAP_GO_LEFT_RIGHT  A0 = go (relaxed = slow down), A1 = steer: medium flex LEFT, strong flex RIGHT.
%   [cmd, state] = map_go_left_right(values, settings, state, KEY)   (signature: see map_go_brake.m)
%
%   Channel 1 (A0): same as map_go_right. Active = FWD (speed up), relaxed = SLOW (slow down to 0).
%   Channel 2 (A1): two strength levels, set by two sliders in the drive window:
%     low  = "Activation level"  (settings.level)
%     high = "Right-turn level"  (settings.level2)
%     - at or above high              -> RIGHT at once
%     - between low and high for LEFT_DWELL_TICKS ticks (never reaching high) -> LEFT
%     - at or below low (relaxed)     -> no steering bit: the STM32 eases the wheels back to straight
%   The direction is latched until Channel 2 relaxes. So relaxing from a right turn (which passes
%   through the medium band) never flicks left, and squeezing harder during a left turn stays left.
%   To change direction: relax, then flex again.
%
%   Why the delay on LEFT: the controller output is smoothed, so a quick strong flex spends ~150 ms in
%   the medium band on its way up. If strong flexes still start a left turn, raise Channel 2's Speed
%   slider (less smoothing) or LEFT_DWELL_TICKS below.
%
%   Needs a proportional controller (control03b or control01). control04 is on/off (0 or 1), so with
%   it Channel 2 can only turn right.

LEFT_DWELL_TICKS = 5;      % ticks of 50 ms in the medium band before LEFT (5 = 250 ms)
LEVEL2_DEFAULT   = 0.80;   % used only if the caller gives no settings.level2

if ~isfield(state, 'dir')
    state.dir = 0;         % steering bit being held: 0 (none), KEY.LEFT or KEY.RIGHT
    state.bandTicks = 0;   % ticks spent in the medium band since Channel 2 became active
end
low = settings.level;
if isfield(settings, 'level2')
    high = settings.level2;
else
    high = LEVEL2_DEFAULT;
end

% Channel 1: speed
if values(1) > low
    cmd = KEY.FWD;
else
    cmd = KEY.SLOW;
end

% Channel 2: steering
v = values(2);
if v <= low
    state.dir = 0;                         % relaxed: release the latch
    state.bandTicks = 0;
elseif state.dir == 0
    if v >= high
        state.dir = KEY.RIGHT;
    else
        state.bandTicks = state.bandTicks + 1;
        if state.bandTicks >= LEFT_DWELL_TICKS
            state.dir = KEY.LEFT;
        end
    end
end

cmd = uint8(bitor(cmd, state.dir));
end
