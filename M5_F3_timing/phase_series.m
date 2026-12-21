function S = phase_series(t, Tsim, ppm, seed)
%PHASE_SERIES  FR-3.1 ESP32 timer-ISR model: FSYNC and PPS edge times.
%  One hardware-timer ISR toggles FSYNC every tick and PPS every
%  t.esp.ppsDiv ticks. ISR jitter is common to both pins; the PPS pin is
%  written t.esp.pinSkew after FSYNC. ppm is the crystal error.
if nargin < 4, seed = 1; end
rng(seed);
k    = (0:floor(Tsim/t.esp.Tfsync)).';
ideal = t.esp.t0 + k*t.esp.Tfsync;                 % true (GPS-like) time
tick  = t.esp.t0 + k*t.esp.Tfsync*(1 + ppm*1e-6);  % what the crystal produces
jit   = t.esp.isrJit*(2*rand(size(k)) - 1);
S.k = k;  S.fsync = tick + jit;
isP = mod(k, t.esp.ppsDiv) == 0;
S.pps = S.fsync(isP) + t.esp.pinSkew;
S.ppsMinusFsync = S.pps - S.fsync(isP);
S.interval = diff(S.fsync);
S.drift = S.fsync - ideal;                           % vs true time
S.ppm = ppm;
end
