%RUN_M5  M5 (F3) sync timing: ESP32 timer, trigger path, skew Monte Carlo,
%  GPRMC, Line1 return network, E4 predictions.
p = params_board();  t = params_timing(p);
rep = fullfile(p.dir.M5, 'reports');  if ~isfolder(rep), mkdir(rep); end
fprintf('M5  wire delays from %s\n', t.wire.src);

% FR-3.1 timer ISR: 10 min at nominal, +ppm and -ppm
ph0 = phase_series(t, 600, 0);  phP = phase_series(t, 600, +t.esp.clkPpm);  phN = phase_series(t, 600, -t.esp.clkPpm);
fprintf('M5  FSYNC interval %.3f-%.3f us, PPS-FSYNC %.2f us, drift after 600 s at +/-%g ppm: %.2f ms\n', ...
    min(ph0.interval)*1e6, max(ph0.interval)*1e6, mean(ph0.ppsMinusFsync)*1e6, t.esp.clkPpm, phP.drift(end)*1e3);

% FR-3.2/3.3 trigger path
[ton, toff, d] = trigger_path(t);
trig = table(t.cams.', t.wire.t50.'*1e9, d.tb.'*1e9, d.tr.'*1e9, ton.'*1e9, d.ts.'*1e9, toff.'*1e9, ...
    'VariableNames', {'camera','wire_ns','baseRC_ns','rise_ns','ton_ns','storage_ns','toff_ns'});
disp(trig);  fprintf('M5  IB1 %.2f mA, IC %.1f mA, forced beta %.1f\n', d.IB1(1)*1e3, d.IC*1e3, d.forcedBeta(1));
writetable(trig, fullfile(rep, 'm5_trigger_path.csv'));

% FR-3.4 skew Monte Carlo
tic;  mc = skew_mc(t);  tMC = toc;
disp(mc.summary);  fprintf('M5  Monte Carlo %d x %d frames in %.2f s, board target %s\n', t.mc.runs, t.mc.frames, tMC, string(mc.pass));
writetable(mc.summary, fullfile(rep, 'm5_skew.csv'));

% FR-3.5 GPRMC
G = gprmc_check(t);  disp(G.table);  writetable(G.table, fullfile(rep, 'm5_gprmc.csv'));

% FR-3.6 Line1 RC: closed form, Simscape, tolerance spread
L = line1_rc(t);
S = line1_model(t, fullfile(p.dir.M5, 'camsync_line1.slx'));
rng(2);  n = 2000;
Lmc = line1_rc(t, t.l1.R4*(1+t.l1.Rtol*(2*rand(n,1)-1)), t.l1.R5*(1+t.l1.Rtol*(2*rand(n,1)-1)), ...
               t.l1.C4*(1+t.l1.Ctol*(2*rand(n,1)-1)));
l1 = table({'켜짐: 노드 하강 → VIL';'꺼짐: 노드 상승 → VIH'}, [L.tauOn; L.tauOff]*1e6, [L.tFall; L.tRise]*1e6, ...
    [S.tFall; S.tRise]*1e6, [prctile(Lmc.tFall,0.15); prctile(Lmc.tRise,0.15)]*1e6, [prctile(Lmc.tFall,99.85); prctile(Lmc.tRise,99.85)]*1e6, ...
    'VariableNames', {'edge','tau_us','hand_us','simscape_us','tol_min_us','tol_max_us'});
disp(l1);  writetable(l1, fullfile(rep, 'm5_line1.csv'));

% FR-3.8 E4 predictions
E4 = e4_predict(t);  disp(E4);  writetable(E4, fullfile(rep, 'm5_e4_prediction.csv'));

% Simulink nominal model, cross-check against the event engine
E = sim_timing_model(t, fullfile(p.dir.M5, 'camsync_timing.slx'));
eng = t.esp.t0 + ton + t.cam.lat + t.cam.TD;          % first exposure per camera
simv = cellfun(@(c) c(1), E.rise(6:9));
xchk = table(t.cams.', eng.'*1e3, simv.'*1e3, (simv - eng).'*1e6, ...
    'VariableNames', {'camera','engine_ms','simulink_ms','diff_us'});
disp(xchk);  writetable(xchk, fullfile(rep, 'm5_simulink_check.csv'));

save(fullfile(rep, 'm5_results.mat'), 't', 'trig', 'mc', 'G', 'L', 'S', 'l1', 'E4', 'xchk', 'ph0', 'phP', 'phN');
m5_figures(t, ph0, phP, phN, mc, S, E, rep);
fprintf('M5  done\n');
