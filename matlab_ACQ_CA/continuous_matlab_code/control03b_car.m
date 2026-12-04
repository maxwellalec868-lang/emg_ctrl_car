function [u,r,target] = control03b_car(x, rest, contraction, threshold, sensitivity, alpha, baseline, previous)
% Reconstructed controller, NOT the missing original control03b source.
% x: N x 2 DC-corrected voltage samples; parameters in channel order.
% Based on user's earlier control03: RMS, threshold, normalize, smooth.
assert(size(x,2)==2 && all(isfinite(x(:))), 'Invalid EMG window.');
assert(all(contraction > rest) && all(alpha > 0 & alpha <= 1) && ...
    all(baseline >= 0 & baseline < 1) && all(sensitivity > 0), 'Invalid controller settings.');
r = sqrt(mean(x.^2,1));
target = min(1,max(0,(r-rest)./(contraction-rest)));
target = max(0,(target-baseline)./(1-baseline));
target(r < threshold.*sensitivity) = 0;
u = min(1,max(0,(1-alpha).*previous+alpha.*target));
end
