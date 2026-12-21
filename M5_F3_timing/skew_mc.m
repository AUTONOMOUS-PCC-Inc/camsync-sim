function R = skew_mc(t)
%SKEW_MC  FR-3.4 Monte Carlo of channel-to-channel exposure skew.
%  Per run (one built board + 4 cameras): R1x tolerance, hFE, switching
%  speed, camera clock ppm. Per frame: camera jitter. ISR jitter is common
%  to all channels, so it does not enter the skew.
%  Skew of a frame = max - min over cameras of (exposure start - TriggerDelay).
rng(t.mc.seed);
M = t.mc.runs;  F = t.mc.frames;  N = 4;
hFE = t.q.hFE(1) + diff(t.q.hFE)*rand(M,N);
R1  = t.q.R1*(1 + t.q.R1tol*(2*rand(M,N) - 1));
uT  = t.q.uT(1) + diff(t.q.uT)*rand(M,N);
[ton, toff] = trigger_path(t, hFE, R1, uT);           % M x N
cppm = t.cam.ppm(1) + diff(t.cam.ppm)*rand(M,N);
tdErr = t.cam.TD .* cppm*1e-6;                         % TriggerDelay clock error
jit  = t.cam.jit*randn(M,N,F);

R.boardOn   = max(ton,[],2)  - min(ton,[],2);           % M x 1
R.boardOff  = max(toff,[],2) - min(toff,[],2);
sysRaw = ton + t.cam.lat + tdErr + jit;                 % M x N x F
sysCal = ton + tdErr + jit;                             % per-camera latency removed
R.sysRaw = reshape(max(sysRaw,[],2) - min(sysRaw,[],2), [], 1);
R.sysCal = reshape(max(sysCal,[],2) - min(sysCal,[],2), [], 1);
R.ton = ton;  R.toff = toff;  R.hFE = hFE;  R.tdErr = tdErr;
pct = @(x) prctile(x, 99.7);
R.summary = table( ...
    {'보드만 (상승)';'보드만 (하강, 참고)';'시스템, 카메라 지연 보정 전';'시스템, 카메라별 지연 보정 후'}, ...
    [median(R.boardOn); median(R.boardOff); median(R.sysRaw); median(R.sysCal)]*1e6, ...
    [pct(R.boardOn); pct(R.boardOff); pct(R.sysRaw); pct(R.sysCal)]*1e6, ...
    'VariableNames', {'case','median_us','p99_7_us'});
R.pass = pct(R.boardOn) <= t.mc.skewTarget;
end
