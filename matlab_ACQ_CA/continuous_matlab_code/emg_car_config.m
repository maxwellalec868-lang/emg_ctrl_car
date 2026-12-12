function cfg = emg_car_config()
% Explicit defaults. Tune before measured trials; freeze afterwards.
cfg.dryRun = true;               % Never sends movement commands by default
cfg.useOriginal = false;         % True only if actual control03b.m is supplied
cfg.fs = 1000;
cfg.baud = 250000;
cfg.period = 0.05;                % 20 Hz, matches STM32
cfg.stale = 0.10;                 % Host-side data freshness limit (seconds)
cfg.channelOrder = [1 2];        % [left right] = [A0 A1]
cfg.sensitivity = [1 1];          % Rest-derived RMS threshold multiplier
cfg.alpha = [0.25 0.25];          % Smoothing per 50 ms update, not sample
cfg.baseline = [0 0];             % Normalized dead zone before smoothing
cfg.on = 0.25;                   % Turn-on threshold (normalized amplitude)
cfg.off = 0.15;                  % Turn-off threshold (hysteresis)
cfg.subject = 'S01';
cfg.trial = 1;
cfg.logFolder = fullfile(pwd,'car_trials');
end
