function [cmd, active, armed] = emg_car_command(u, active, armed, valid, cfg)
% Alec's binary protocol. Hysteresis; co-contraction cancels steering.
% Movement is never armed implicitly. Both muscles active means forward, centered target.
cmd = uint8(16); % E-STOP (NOT 0: zero is cruise on STM32)
if ~valid || any(~isfinite(u))
    active = [false false]; armed = false; return
end
active = (u >= cfg.on) | (active & u > cfg.off);
if ~armed, return; end
cmd = uint8(1); % W: forward ramp to STM32 speed cap
if active(1) && ~active(2), cmd = bitor(cmd,uint8(4)); end % A: left
if active(2) && ~active(1), cmd = bitor(cmd,uint8(8)); end % D: right
end
