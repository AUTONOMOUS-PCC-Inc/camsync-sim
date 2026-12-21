function R = trigger_ckt(x, t, Rint, mdlFile)
%TRIGGER_CKT  FR-3.7 transistor-level model of one trigger channel.
%  ESP32 pin (ideal source, 2 ns edge, Rout) -> R1x 1 k -> 2N2222A base.
%  VBUS 4.78 V -> R3x 150 -> camera input (Rint + opto LED) -> collector.
%  Returns delay from the source 50 % edge to IC 90 % (on) and IC 10 % (off).
[~, mdl] = fileparts(mdlFile);
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl);
Tend = 9e-6;
set_param(mdl, 'Solver','ode23t', 'MaxStep','2e-10', 'RelTol','1e-5', 'StopTime',num2str(Tend), ...
    'ReturnWorkspaceOutputs','on');
t0 = 3e-6;  tr = x.drv.tr;  th = x.drv.high;   % start late: let the initial transient die out
src = [0 0; t0 0; t0+tr x.drv.Voh; t0+tr+th x.drv.Voh; t0+2*tr+th 0; Tend 0];
assignin('base', 'm6_src', src);
F = 'fl_lib/Electrical/';
b = @(lib, n, xx, yy, varargin) add_block(lib, [mdl '/' n], 'Position',[xx yy xx+40 yy+40], varargin{:});
b('simulink/Sources/From Workspace', 'pin', 20, 40, 'VariableName','m6_src', 'Interpolate','on');
b('nesl_utility/Simulink-PS Converter', 'S2P', 90, 40, 'Unit','V');
b([F 'Electrical Sources/Controlled Voltage Source'], 'VESP', 160, 40);
b([F 'Electrical Elements/Resistor'], 'Rout', 240, 20, 'R', num2str(x.drv.Rout));
b([F 'Electrical Elements/Resistor'], 'R1', 320, 20, 'R', num2str(t.q.R1));
b('ee_lib/Additional Components/SPICE Semiconductors/SPICE NPN', 'Q', 420, 120);
b([F 'Electrical Sources/DC Voltage Source'], 'VBUS', 600, 20, 'v0', num2str(t.q.VBUS));
b([F 'Electrical Elements/Resistor'], 'R3', 680, 20, 'R', num2str(t.q.R3));
b([F 'Electrical Elements/Resistor'], 'Rint', 760, 20, 'R', num2str(max(Rint,1e-3)));
b('ee_lib/Semiconductors & Converters/Diode', 'LED', 840, 20, 'Vf', num2str(x.cam.Vf), 'Ron', num2str(x.cam.Ron));
b([F 'Electrical Elements/Capacitor'], 'Cled', 840, 100, 'c', num2str(x.cam.Cj));
b([F 'Electrical Sensors/Current Sensor'], 'IC', 760, 120);
b([F 'Electrical Sensors/Voltage Sensor'], 'VB', 420, 220);
b([F 'Electrical Elements/Electrical Reference'], 'GND', 420, 320);
b('nesl_utility/Solver Configuration', 'SC', 160, 320);
b('nesl_utility/PS-Simulink Converter', 'P2S1', 860, 220, 'Unit','A');
b('nesl_utility/PS-Simulink Converter', 'P2S2', 500, 240, 'Unit','V');
b('simulink/Sinks/To Workspace', 'ic', 940, 220, 'VariableName','ic', 'SaveFormat','Array');
b('simulink/Sinks/To Workspace', 'vb', 580, 240, 'VariableName','vb', 'SaveFormat','Array');
qn = fieldnames(x.q);
if isfield(x, 'cParam'), set_param([mdl '/Q'], 'C_param', x.cParam); end   % junction capacitance + transit-time model on
for k = 1:numel(qn), set_param([mdl '/Q'], qn{k}, num2str(x.q.(qn{k}), 10)); end
% start from the OFF state: VBE 0, VCE = VBUS - LED Vf
set_param([mdl '/Q'], 'IC_given','2', 'ICVBE','0', 'ICVCE', num2str(t.q.VBUS - x.cam.Vf));
ph = @(n) get_param([mdl '/' n], 'PortHandles');
cn = @(a, c) add_line(mdl, a, c, 'autorouting','on');
pV = ph('VESP'); pRo = ph('Rout'); pR1 = ph('R1'); pQ = ph('Q'); pVB = ph('VBUS'); pR3 = ph('R3');
pRi = ph('Rint'); pD = ph('LED'); pCl = ph('Cled'); pI = ph('IC'); pS = ph('VB'); pG = ph('GND'); pSC = ph('SC');
add_line(mdl, 'pin/1', 'S2P/1');
cn(ph('S2P').RConn(1), pV.RConn(1));                   % PS input s
cn(pV.LConn(1), pRo.LConn(1));  cn(pRo.RConn(1), pR1.LConn(1));
cn(pR1.RConn(1), pQ.LConn(1));                          % base
cn(pV.RConn(2), pG.LConn(1));  cn(pSC.RConn(1), pG.LConn(1));
cn(pVB.LConn(1), pR3.LConn(1));  cn(pVB.RConn(1), pG.LConn(1));
% sensor in series with the LED only: it reads the LED (light) current;
% the LED junction capacitance sits across sensor + LED
cn(pR3.RConn(1), pRi.LConn(1));  cn(pRi.RConn(1), pI.LConn(1));
cn(pI.RConn(2), pD.LConn(1));    cn(pD.RConn(1), pQ.RConn(1));   % LED cathode to collector
cn(pRi.RConn(1), pCl.LConn(1));  cn(pCl.RConn(1), pQ.RConn(1));
cn(pQ.RConn(2), pG.LConn(1));                           % emitter
if numel(pQ.RConn) > 2, cn(pQ.RConn(3), pG.LConn(1)); end   % substrate
cn(pS.LConn(1), pQ.LConn(1));  cn(pS.RConn(2), pG.LConn(1));
cn(pI.RConn(1), ph('P2S1').LConn(1));  cn(pS.RConn(1), ph('P2S2').LConn(1));
add_line(mdl, 'P2S1/1', 'ic/1');  add_line(mdl, 'P2S2/1', 'vb/1');
save_system(mdl, mdlFile);
out = sim(mdl);
R.t = out.tout;  R.ic = out.ic;  R.vb = out.vb;
ts50f0 = t0 + 1.5*tr + th;
R.Ion = interp1(R.t, R.ic, ts50f0 - 0.05e-6);            % settled LED current
ts50r = t0 + tr/2;  ts50f = t0 + 1.5*tr + th;
k1 = find(R.t > t0 & R.ic >= 0.9*R.Ion, 1);
k2 = find(R.t > ts50f & R.ic <= 0.1*R.Ion, 1);
R.ton  = R.t(k1) - ts50r;
R.toff = R.t(k2) - ts50f;
k3 = find(R.t > ts50f & R.ic <= 0.9*R.Ion, 1);
R.tstorage = R.t(k3) - ts50f;
R.t0 = t0;  R.Rint = Rint;
R.overshoot = max(R.ic)/R.Ion - 1;
close_system(mdl, 0);
end
