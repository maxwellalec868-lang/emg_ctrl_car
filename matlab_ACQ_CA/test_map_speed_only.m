%TEST_MAP_SPEED_ONLY  Offline checks for map_speed_only (one-channel speed control). No boards needed.
%   cd matlab_ACQ_CA; test_map_speed_only

here = fileparts(mfilename('fullpath'));
addpath(here, fullfile(here, 'mappings'));
KEY = struct('FWD', 1, 'SLOW', 2, 'LEFT', 4, 'RIGHT', 8, 'ESTOP', 16);

for ch = 1:2
    other = 3 - ch;
    cfg = struct('level', 0.20, 'level2', 0.80, 'stopped', false, 'channel', ch);
    v = [0 0];
    v(ch) = 0.8;
    [c, ~] = map_speed_only(v, cfg, struct(), KEY);
    assert(c == KEY.FWD, 'Channel %d flexed -> FWD', ch);
    v = [0 0];
    [c, ~] = map_speed_only(v, cfg, struct(), KEY);
    assert(c == KEY.SLOW, 'Channel %d relaxed -> SLOW', ch);
    v(other) = 1;
    [c, ~] = map_speed_only(v, cfg, struct(), KEY);
    assert(c == KEY.SLOW, 'Channel %d: the other channel flexed has no effect', ch);
    v(ch) = 0.2;
    [c, ~] = map_speed_only(v, cfg, struct(), KEY);
    assert(c == KEY.SLOW, 'Channel %d: exactly at the level is not active (same rule as the others)', ch);
    for x = 0:0.05:1
        v = [x 1-x];
        [c, ~] = map_speed_only(v, cfg, struct(), KEY);
        assert(~bitand(c, KEY.LEFT + KEY.RIGHT), 'Never steers');
    end
end

disp('test_map_speed_only: all checks passed.');
