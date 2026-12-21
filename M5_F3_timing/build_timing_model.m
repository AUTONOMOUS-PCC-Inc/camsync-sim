function mdl = build_timing_model(t, mdlFile)
%BUILD_TIMING_MODEL  FR-3.1/3.2 nominal Simulink behaviour model.
%  ESP32 timer ISR (FSYNC 10 Hz, PPS 1 Hz) -> PPS buffer -> J5,
%  GPRMC transmit window, and four trigger channels:
%  FSYNC -> board + 2N2222A (ton) -> Line0 -> camera latency + TriggerDelay -> exposure.
%  Fixed step 1 us, so ns-level board delays only show as sub-step interpolation.
[~, mdl] = fileparts(mdlFile);
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl);
set_param(mdl, 'Solver','ode1', 'FixedStep','1e-6', 'StopTime','0.25', ...
    'SaveTime','on', 'ReturnWorkspaceOutputs','on');
P = 'simulink/Sources/Pulse Generator';  D = 'simulink/Continuous/Transport Delay';
pg = @(name, per, hi, ph, y) add_block(P, [mdl '/' name], 'PulseType','Time based', ...
    'Amplitude','1', 'Period',num2str(per,15), 'PulseWidth',num2str(100*hi/per,15), ...
    'PhaseDelay',num2str(ph,15), 'Position',[30 y 90 y+30]);
td = @(name, del, x, y) add_block(D, [mdl '/' name], 'DelayTime',num2str(del,15), ...
    'BufferSize','300000', 'Position',[x y x+70 y+30]);
pg('FSYNC', t.esp.Tfsync, t.esp.fsyncHigh, t.esp.t0, 40);
pg('PPS',   1, t.esp.ppsHigh, t.esp.t0 + t.esp.pinSkew, 400);
pg('GPRMC_TX', 1, gprmc_check(t).dur, t.esp.t0 + t.esp.pinSkew + t.nmea.start + t.nmea.txDelay, 470);
td('U1_74AHCT125', t.pps.tpd(1), 150, 400);
ton = trigger_path(t);
names = {'FSYNC'};
add_block('simulink/Signal Routing/Mux', [mdl '/Mux'], 'Inputs','12', 'Position',[600 20 610 560]);
add_line(mdl, 'FSYNC/1', 'Mux/1');
for i = 1:4
    y = 80 + 75*(i-1);
    td(sprintf('Q%d',i), ton(i), 150, y);
    td(sprintf('CAM%d',i), t.cam.lat(i) + t.cam.TD(i), 300, y);
    add_line(mdl, 'FSYNC/1', sprintf('Q%d/1',i), 'autorouting','on');
    add_line(mdl, sprintf('Q%d/1',i), sprintf('CAM%d/1',i));
    add_line(mdl, sprintf('Q%d/1',i), sprintf('Mux/%d',1+i), 'autorouting','on');
    add_line(mdl, sprintf('CAM%d/1',i), sprintf('Mux/%d',5+i), 'autorouting','on');
end
add_line(mdl, 'PPS/1', 'U1_74AHCT125/1');
add_line(mdl, 'PPS/1', 'Mux/10', 'autorouting','on');
add_line(mdl, 'U1_74AHCT125/1', 'Mux/11', 'autorouting','on');
add_line(mdl, 'GPRMC_TX/1', 'Mux/12', 'autorouting','on');
add_block('simulink/Sinks/To Workspace', [mdl '/sig'], 'VariableName','sig', ...
    'SaveFormat','Array', 'Position',[660 275 720 305]);
add_line(mdl, 'Mux/1', 'sig/1');
save_system(mdl, mdlFile);
end
