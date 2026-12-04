%TEST_MAP_CONTINUOUS  Offline checks for map_continuous and control03b_car. No boards or ports needed.
%   cd matlab_ACQ_CA; test_map_continuous
%   Ported from the partner's test_emg_car.m (continuous_matlab_code/) to this repo's interfaces.

here = fileparts(mfilename('fullpath'));
addpath(here, fullfile(here, 'mappings'), fullfile(here, 'kirby_matlab_code'));
KEY = struct('FWD', 1, 'SLOW', 2, 'LEFT', 4, 'RIGHT', 8, 'ESTOP', 16);
cfg = struct('level', 0.25, 'level2', 0.80, 'stopped', false);   % on 0.25, off 0.15 (partner's)

%% map_continuous
s = struct();
[c, s] = map_continuous([0.8 0], cfg, s, KEY);  assert(c == 16, 'Starts disarmed: flexed at start -> E-STOP');
[c, s] = map_continuous([0 0], cfg, s, KEY);    assert(c == 1 && s.armed, 'Relaxed -> arms -> FWD');
[c, s] = map_continuous([0.8 0], cfg, s, KEY);  assert(c == 5, 'A2 only -> FWD+LEFT (0x05)');
[c, s] = map_continuous([0.2 0], cfg, s, KEY);  assert(c == 5, 'Hysteresis: 0.2 is above off 0.15 -> still LEFT');
[c, s] = map_continuous([0.1 0], cfg, s, KEY);  assert(c == 1, 'Below off -> FWD');
[c, s] = map_continuous([0.2 0], cfg, s, KEY);  assert(c == 1, 'Hysteresis: 0.2 is below on 0.25 -> stays off');
[c, s] = map_continuous([0 0.8], cfg, s, KEY);  assert(c == 9, 'A3 only -> FWD+RIGHT (0x09)');
[c, s] = map_continuous([0.8 0.8], cfg, s, KEY); assert(c == 1, 'Both -> FWD, steering cancels');
[c, s] = map_continuous([0 0.8], cfg, s, KEY);  assert(c == 9, 'Back to A3 only -> RIGHT');
stopped = cfg; stopped.stopped = true;
[c, s] = map_continuous([0 0], stopped, s, KEY); assert(c == 16 && ~s.armed, 'Stopped -> disarmed');
[c, s] = map_continuous([0.8 0], cfg, s, KEY);  assert(c == 16, 'After a stop, flexed -> stays disarmed');
[c, ~] = map_continuous([0 0], cfg, s, KEY);    assert(c == 1, 'Relax -> re-arms');
[c, ~] = map_continuous([0 0], rmfield(cfg, 'stopped'), struct(), KEY);
assert(c == 1, 'Works without settings.stopped');

%% control03b_car (partner's math, as the partner's test checks it)
rest = [.02 .02]; contraction = [.20 .20]; threshold = [.04 .04];
x = repmat([.20 .02], 250, 1); x(2:2:end, :) = -x(2:2:end, :);
[u, r] = control03b_car(x, rest, contraction, threshold, [1 1], [1 1], [0 0], [0 0]);
assert(max(abs(r - [.20 .02])) < 1e-10 && max(abs(u - [1 0])) < 1e-10, 'control03b_car full scale');
u = control03b_car(x, rest, contraction, threshold, [1 1], [.25 .25], [0 0], [0 0]);
assert(max(abs(u - [.25 0])) < 1e-10, 'control03b_car smoothing');

%% control03b_car through run_controller = direct calls, per channel, with smoothing memory
cal = struct('window', 250, 'threshold', threshold, 'rest_rms', rest, 'mean_contr_rms', contraction);
sl = struct('sensitivity', [1 1.2], 'speed', [.25 .5], 'baseline', [0 .1]);
rng(1);
data = 0.1 * randn(2000, 2) .* [1 2];
run_controller("reset");
prev = [0 0];
for k = 250:50:2000
    for ch = 1:2
        buf = struct('data', data(1:k, ch), 'ptr', k + 1);
        got = run_controller("control03b_car", buf, ch, cal, sl);
        want = control03b_car(repmat(data(k-249:k, ch), 1, 2), rest, contraction, threshold, ...
            sl.sensitivity([ch ch]), sl.speed([ch ch]), sl.baseline([ch ch]), prev([ch ch]));
        assert(abs(got - want(1)) < 1e-12, 'run_controller("control03b_car") differs from a direct call');
        prev(ch) = want(1);
    end
end
run_controller("reset");
buf = struct('data', data(1:250, 1), 'ptr', 251);
want = control03b_car(repmat(data(1:250, 1), 1, 2), rest, contraction, threshold, [1 1], [.25 .25], [0 0], [0 0]);
assert(abs(run_controller("control03b_car", buf, 1, cal, sl) - want(1)) < 1e-12, 'reset clears its memory');
buf = struct('data', [nan(100, 1); data(1:100, 1)], 'ptr', 201);
assert(run_controller("control03b_car", buf, 1, cal, sl) == 0, 'Fewer samples than the window -> 0');

disp('test_map_continuous: all checks passed.');
