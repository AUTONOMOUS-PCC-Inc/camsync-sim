function t = params_timing(p)
%PARAMS_TIMING  Every timing value used by M5 (F3), in one place.
%  Source tags:  [DS] datasheet   [MEAS] measured, AVP-Research vault
%                [M4] computed in M4   [BOM] parts list   [EST] estimate (open item)
if nargin < 1, p = params_board(); end
t.cams = {'CAM1','CAM2','CAM3','CAM4'};   % J1..J4 / R11..R14 / Q1..Q4

% ---- ESP32-S3 hardware-timer ISR (FR-3.1) ------------------------------
t.esp.Tfsync    = 0.1;      % s, FSYNC 10 Hz                       [MEAS SEM 09-29]
t.esp.ppsDiv    = 10;       % PPS on every 10th tick, same ISR     [MEAS 연구계획 v0.4]
t.esp.t0        = 1e-3;     % s, first tick in the models
t.esp.clkPpm    = 10;       % ppm (+/-), 40 MHz module crystal      [EST]
t.esp.isrJit    = 1e-6;     % s (+/-, uniform): interval 99,999-100,001 us [MEAS P3 단편 §6]
t.esp.pinSkew   = 1e-6;     % s, PPS pin after FSYNC pin           [MEAS GNSSMimic 비교 노트]
t.esp.fsyncHigh = 1e-3;     % s, FSYNC high time                   [EST, PRD Q4]
t.esp.ppsHigh   = 0.1;      % s, PPS high time                     [EST, PRD Q4]
t.esp.VDD = 3.3;  t.esp.VIL = 0.25*3.3;  t.esp.VIH = 0.75*3.3;     % [DS ESP32-S3]

% ---- board wiring + 2N2222A trigger stage (FR-3.2, FR-3.3) ------------
t.wire.t50   = [0.481 0.514 0.556 0.528]*1e-9;  % s, FSYNC pad t50, tr 2 ns [M4]
t.wire.tBase = [6.02 6.06 6.04 6.07]*1e-9;      % s, base reaches 0.6 V     [M4]
t.wire.src   = 'M4 기본값';
m4 = fullfile(p.dir.M4, 'reports', 'm4_results.mat');
if isfile(m4)
    S = load(m4);
    if isfield(S, 'res') && isfield(S.res, 'ring')
        rg = S.res.ring;
        r = rg(strcmp(rg.net,'FSYNC') & rg.tr_ns==2, :);
        if height(r) == 4
            t.wire.t50 = r.t50_ns.'*1e-9;  t.wire.tBase = r.tBaseOn_ns.'*1e-9;
            t.wire.src = 'm4_results.mat';
        end
    end
end
t.q.R1 = 1000;  t.q.R1tol = 0.05;            % [BOM] R11-R14 1 k, 5 %
t.q.Vfsync = 3.0235;                         % V at the pads, steady state [M4]
t.q.Vbe = 0.7;  t.q.Vcesat = 0.2;            % [DS]
t.q.R3 = 150;  t.q.VBUS = 4.78;              % [BOM] R31-R34, [MEAS] VBUS
t.q.VfOpto = 1.2;                            % camera Line0 opto LED Vf [EST]
t.q.hFE = [75 300];                          % [DS 2N2222A, IC 10-150 mA], uniform
t.q.td   = 10e-9;  t.q.trDS = 25e-9;  t.q.tsDS = 225e-9;  t.q.tfDS = 60e-9;  % [DS max]
% charge-control time constants from the datasheet test point
% (IC 150 mA, IB1 = IB2 = 15 mA, hFE taken as 100)
t.q.tauT = t.q.trDS / log(15/(15 - 0.9*150/100));
t.q.tauS = t.q.tsDS / log((15+15)/(150/100 + 15));
t.q.uT   = [0.5 1];                          % typical = 0.5-1 x datasheet max [EST]

% ---- camera Daheng MER2-240-159U3C (FR-3.2) ---------------------------
t.cam.TD   = [25 75 0 50]*1e-3;      % TriggerDelay CAM1..CAM4        [MEAS 연구계획 v0.4]
t.cam.lat  = [13.0 11.0 4.5 12.0]*1e-6;  % trigger -> exposure per camera [MEAS P3 단편 §7-2]
t.cam.latCommon = [11.5 12.8]*1e-6;  % common value, two sessions      [MEAS]
t.cam.ppm  = [-0.2 9.1];             % camera clock drift range        [MEAS P1 노트]
t.cam.jit  = 0.5e-6;                 % s, 1-sigma frame-to-frame       [EST]
t.cam.expo = 8e-3;                   % s, exposure time                [EST, P3 노출 번짐 8 ms]
t.cam.optoOn  = 2e-6;                % s, Line1 opto output turn-on   [EST]
t.cam.optoOff = 20e-6;               % s, Line1 opto output turn-off  [EST]
t.cam.Ron     = 1;                   % ohm, opto output when on       [EST]

% ---- PPS buffer and GPRMC (FR-3.5) -----------------------------------
t.pps.tpd = [5.3 7.5]*1e-9;          % 74AHCT125 typ/max, VCC 5 V, CL 50 pF [DS]
t.nmea.baud = 9600;  t.nmea.bits = 10;  t.nmea.bytes = 72;   % 8N1        [MEAS SEM 08-25]
t.nmea.start = 50e-3;                % s after PPS                    [MEAS 노트 권장값]
t.nmea.txDelay = 1e-6;               % MAX3232 driver, slew 6-30 V/us [DS, EST]
t.nmea.doneMax = 0.300;              % finish within 300 ms of PPS    [노트]
t.nmea.startMax = 0.625;             % start no later than 625 ms     [다른 노트]
t.nmea.uartClk = 80e6;               % ESP32-S3 UART APB clock        [DS]

% ---- Line1 return network (FR-3.6) -----------------------------------
t.l1.R5 = 100;  t.l1.R4 = 4700;  t.l1.C4 = 10e-9;               % [BOM]
t.l1.Rtol = 0.05;  t.l1.Ctol = 0.10;                            % [EST]

% ---- Monte Carlo (FR-3.4) --------------------------------------------
t.mc.runs = 1000;  t.mc.frames = 100;  t.mc.seed = 1;
t.mc.skewTarget = 10e-6;             % board contribution target      [PRD 제안]
end
