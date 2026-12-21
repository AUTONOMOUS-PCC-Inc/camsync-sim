function x = params_ext(p)
%PARAMS_EXT  Parameters for M6 extensions. Source tags as in params_timing.m.
if nargin < 1, p = params_board(); end
% ---- FR-3.7 transistor-level trigger (Simscape Electrical) ----------
% 2N2222A Gummel-Poon SPICE model (widely used Philips/Fairchild set)  [DS SPICE]
x.q = struct('IS',14.34e-15,'BF',255.9,'NF',1,'VAF',74.03,'IKF',0.2847,'ISE',14.34e-15,'NE',1.307, ...
    'BR',6.092,'NR',1,'RB',10,'RC',1,'CJE',22.01e-12,'VJE',0.75,'MJE',0.377,'TF',411.1e-12, ...
    'XTF',3,'VTF',1.7,'ITF',0.6,'CJC',7.306e-12,'VJC',0.75,'MJC',0.3416,'TR',46.91e-9,'XTB',1.5);
x.drv.Rout = 30;  x.drv.tr = 2e-9;  x.drv.Voh = 3.3;     % ESP32 pin, as M4 [EST]
x.drv.high = 2e-6;                                      % pulse length in the run
% camera Line0 input = opto LED (Vf) + internal series resistance Rint.
% Three readings of the vault data:
%  'M5 가정'      Rint 0     -> IC 22.5 mA (PRD hand calc)
%  '실측 합계'     Line0 total 30-40 mA for 4 cameras -> ~8.75 mA each   [MEAS SEM 08-11]
%  '5 V에서 7 mA' camera spec note: 7 mA at 5 V -> Rint = (5-1.2)/7 mA   [MEAS SEM 09-29]
x.cam.Vf = 1.2;  x.cam.Ron = 2;  x.cam.Cj = 20e-12;      % opto LED [EST]
x.cam.case = {'M5 가정 (Rint 0)', '실측 합계 30-40 mA', '카메라 5 V에서 7 mA'};
x.cam.Rint = [0, (4.78-0.2-1.2)/8.75e-3 - 150, (5-1.2)/7e-3];
% ---- FR-4.6 EM (RF PCB Toolbox) --------------------------------------
x.em.f = linspace(10e6, 1e9, 34);       % Hz
x.em.er = 4.4;  x.em.tand = 0.02;  x.em.h = 1.51e-3;  x.em.t = 35e-6;
% ---- FR-1.8 board FEM (PDE Toolbox) ----------------------------------
x.fem.E = 22e9;  x.fem.nu = 0.15;  x.fem.rho = 1850;     % FR-4 [DS typical]
x.fem.t = 1.6e-3;
x.fem.massTotal = [];                                   % from M2 results if present
x.fem.g = 9.81;  x.fem.nG = 3;                          % 3 g, as M2
x.fem.standoffR = 3.0e-3;                               % M3 standoff face radius (dia 6 mm)
x.fem.sigmaAllow = 200e6;                               % FR-4 flexural strength ~ 340-480 MPa, /2 [EST]
end
