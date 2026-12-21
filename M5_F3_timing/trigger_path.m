function [ton, toff, d] = trigger_path(t, hFE, R1, uT)
%TRIGGER_PATH  FSYNC GPIO edge -> camera Line0 current edge, per channel.
%  Charge-control model of the 2N2222A stage. Inputs may be matrices
%  (runs x 4); t.wire values (1 x 4) expand across rows.
%  ton : rising FSYNC -> transistor saturated (Line0 opto LED on)
%  toff: falling FSYNC -> transistor off (storage + fall)
if nargin < 2, hFE = mean(t.q.hFE)*ones(1,4); end
if nargin < 3, R1  = t.q.R1*ones(1,4); end
if nargin < 4, uT  = ones(1,4); end
IB1 = (t.q.Vfsync - t.q.Vbe) ./ R1;
IC  = (t.q.VBUS - t.q.VfOpto - t.q.Vcesat) / t.q.R3;
IB2 = t.q.Vbe ./ R1;                       % base pulled to 0 V through R1
x   = 0.9*IC ./ (hFE.*IB1);
if any(x(:) >= 1), error('trigger_path:notSaturated', 'transistor not saturated'); end
tr  = uT .* t.q.tauT .* log(1./(1 - x));
ts  = uT .* t.q.tauS .* log((IB1 + IB2) ./ (IC./hFE + IB2));
tf  = uT .* t.q.tfDS;
tb  = t.wire.tBase .* (R1/1000);           % base RC part scales with R1
ton  = t.wire.t50 + tb + t.q.td + tr;
toff = t.wire.t50 + ts + tf;
d = struct('IB1',IB1,'IC',IC,'IB2',IB2,'forcedBeta',IC./IB1,'tr',tr,'ts',ts,'tf',tf,'tb',tb);
end
