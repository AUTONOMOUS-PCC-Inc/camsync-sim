function S = line1_model(t, mdlFile, Ron)
%LINE1_MODEL  FR-3.6 Simscape model of one Line1 return channel.
%  3V3 - R4 - node - C4 - GND;  node - R5 - opto output (variable resistor) - GND.
%  C4 starts at 0 V and charges first; the opto output switches on at 400 us
%  (> 8 tau of R4*C4) and off at 900 us.
if nargin < 3, Ron = t.cam.Ron; end
[~, mdl] = fileparts(mdlFile);
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl);
set_param(mdl, 'Solver','ode23t', 'MaxStep','5e-8', 'RelTol','1e-6', 'StopTime','0.0012', ...
    'ReturnWorkspaceOutputs','on');
E = 'fl_lib/Electrical/Electrical Elements/';
b = @(lib, name, x, y, varargin) add_block(lib, [mdl '/' name], 'Position',[x y x+40 y+40], varargin{:});
b('fl_lib/Electrical/Electrical Sources/DC Voltage Source', 'V3V3', 40, 120, 'v0', num2str(t.esp.VDD));
b([E 'Resistor'],  'R4', 140, 40,  'R', num2str(t.l1.R4));
b([E 'Capacitor'], 'C4', 260, 160, 'c', num2str(t.l1.C4,15));
b([E 'Resistor'],  'R5', 340, 40,  'R', num2str(t.l1.R5));
b([E 'Variable Resistor'], 'OPTO', 460, 120, 'Rmin','1e-3');
b([E 'Electrical Reference'], 'GND', 260, 300);
b('fl_lib/Electrical/Electrical Sensors/Voltage Sensor', 'VS', 600, 140);
b('nesl_utility/Solver Configuration', 'SC', 40, 300);
b('nesl_utility/PS-Simulink Converter', 'PS2SL', 700, 140, 'Unit','V');
b('nesl_utility/Simulink-PS Converter', 'SL2PS', 380, 220, 'Unit','Ohm');
b('simulink/Sources/Pulse Generator', 'expose', 40, 220, 'PulseType','Time based', ...
  'Amplitude', num2str(1e9 - Ron), 'Period','0.002', 'PulseWidth','25', 'PhaseDelay','400e-6');
b('simulink/Math Operations/Bias', 'Roff', 140, 220, 'Bias', num2str(-1e9));
b('simulink/Math Operations/Gain', 'neg', 240, 220, 'Gain','-1');
b('simulink/Sinks/To Workspace', 'v', 800, 140, 'VariableName','v', 'SaveFormat','Array');
ph = @(n) get_param([mdl '/' n], 'PortHandles');
cn = @(a, c) add_line(mdl, a, c, 'autorouting','on');
pV = ph('V3V3'); pR4 = ph('R4'); pC = ph('C4'); pR5 = ph('R5'); pO = ph('OPTO');
pG = ph('GND'); pS = ph('VS'); pSC = ph('SC'); pP = ph('PS2SL'); pL = ph('SL2PS');
cn(pV.LConn(1), pR4.LConn(1));          % + to R4
cn(pR4.RConn(1), pC.LConn(1));          % node
cn(pR4.RConn(1), pR5.LConn(1));
cn(pR4.RConn(1), pS.LConn(1));          % sensor +
cn(pC.RConn(1), pG.LConn(1));
cn(pV.RConn(1), pG.LConn(1));
cn(pS.RConn(2), pG.LConn(1));           % sensor -
cn(pSC.RConn(1), pG.LConn(1));
cn(pS.RConn(1), pP.LConn(1));
% R = 1e9 - (1e9 - Ron)*pulse  ->  pulse 1: Ron, pulse 0: 1e9
add_line(mdl, 'expose/1', 'Roff/1');  add_line(mdl, 'Roff/1', 'neg/1');
add_line(mdl, 'neg/1', 'SL2PS/1');    add_line(mdl, 'PS2SL/1', 'v/1');
% variable resistor: try both orders for (R input, +) on the left side
try
    cn(pL.RConn(1), pO.LConn(1));  cn(pR5.RConn(1), pO.LConn(2));  cn(pO.RConn(1), pG.LConn(1));
    set_param(mdl, 'SimulationCommand','update');
catch
    delete_line(get_param([mdl '/OPTO'],'LineHandles').LConn);
    delete_line(get_param([mdl '/OPTO'],'LineHandles').RConn);
    cn(pL.RConn(1), pO.LConn(2));  cn(pR5.RConn(1), pO.LConn(1));  cn(pO.RConn(1), pG.LConn(1));
end
save_system(mdl, mdlFile);
out = sim(mdl);
S.t = out.tout;  S.v = out.v;
tOn = 400e-6;  tOff = tOn + 0.25*0.002;  S.tOn = tOn;  S.tOff = tOff;
i1 = find(S.t > tOn & S.v <= t.esp.VIL, 1);
i2 = find(S.t > tOff & S.v >= t.esp.VIH, 1);
S.tFall = interp1(S.v(i1-1:i1), S.t(i1-1:i1), t.esp.VIL) - tOn;
S.tRise = interp1(S.v(i2-1:i2), S.t(i2-1:i2), t.esp.VIH) - tOff;
S.Vlow  = min(S.v(S.t > tOn));
close_system(mdl, 0);
end
