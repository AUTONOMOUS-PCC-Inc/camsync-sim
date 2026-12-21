function L = line1_rc(t, R4, R5, C4, Ron)
%LINE1_RC  FR-3.6 closed-form detection delay of the Line1 return network.
%  Line1+ -> R5 (100) -> node CAM_Lx;  R4 (4.7 k) pull-up to 3V3;  C4 (10 nF) to GND.
%  Opto output on: node pulled low through R5 + Ron  -> falling, fast.
%  Opto output off: node recovers through R4          -> rising, slow.
if nargin < 2, R4 = t.l1.R4; end
if nargin < 3, R5 = t.l1.R5; end
if nargin < 4, C4 = t.l1.C4; end
if nargin < 5, Ron = t.cam.Ron; end
V = t.esp.VDD;  Rl = R5 + Ron;
L.Vlow   = V*Rl./(R4 + Rl);
L.tauOn  = (R4.*Rl./(R4 + Rl)).*C4;
L.tauOff = R4.*C4;
L.tFall  = L.tauOn .* log((V - L.Vlow)./(t.esp.VIL - L.Vlow));
L.tRise  = L.tauOff .* log((V - L.Vlow)./(V - t.esp.VIH));
end
