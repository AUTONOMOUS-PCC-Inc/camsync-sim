function [res, W] = line_sim(board, s, net, drv, loads, tr, mdlFile, rebuild)
%LINE_SIM  FR-4.3: Simscape RLC-ladder model of one signal net driven by an ESP32 pin.
%   drv    {ref pin} of the driving pad
%   loads  cell rows {ref pin type}, type 'bjt' (R1x 1 k + base diode + Cbe) or 'cmos' (input C)
%   tr     10-90 % edge of the driver [s]
%   res    table per load: final, overshoot %, undershoot %, rise 10-90 [ns], t50 arrival vs source [ns]
%   W      waveforms (time, source, each load)
%   rebuild  false = reuse the model already built for this net (only the edge changes), default true
if nargin < 8, rebuild = true; end
[~, mdl] = fileparts(mdlFile);
names = arrayfun(@(k) sprintf('v%d', k), (1:size(loads, 1))', 'UniformOutput', false);
PH = @(b) get_param([mdl '/' b], 'PortHandles');
lib.R = 'fl_lib/Electrical/Electrical Elements/Resistor';
lib.L = 'fl_lib/Electrical/Electrical Elements/Inductor';
lib.C = 'fl_lib/Electrical/Electrical Elements/Capacitor';
cnt = 0; nodePort = [];
if rebuild || ~isfile(mdlFile)
    build_model();
else
    load_system(mdlFile);
end
set_param(mdl, 'MaxStep', num2str(min(tr/40, 2e-11)));
% drive and run
t0 = 2e-9; tramp = tr / 0.8;
vdrv = timeseries([0; 0; s.esp.Voh; s.esp.Voh], [0; t0; t0 + tramp; 1]);
o = sim(Simulink.SimulationInput(mdl).setVariable('vdrv', vdrv));
t = o.vsrc.Time; vsrc = o.vsrc.Data;
ts50 = t0 + tramp / 2;
rows = cell(size(loads, 1), 9);
W.t = t; W.vsrc = vsrc; W.vpin = interp1(o.vdrvpin.Time, o.vdrvpin.Data, t);
for k = 1:size(loads, 1)
    v = interp1(o.(names{k}).Time, o.(names{k}).Data, t);
    fin = mean(v(t > t(end) - 5e-9));
    i10 = find(v >= 0.1 * fin, 1); i90 = find(v >= 0.9 * fin, 1); i50 = find(v >= 0.5 * fin, 1);
    [pk, ip] = max(v);
    after = t > t(ip);
    tOn = NaN; vbase = [];
    if strcmp(loads{k,3}, 'bjt')
        vbase = interp1(o.(sprintf('vb%d', k)).Time, o.(sprintf('vb%d', k)).Data, t);
        j = find(vbase >= s.fsync.Vf - 0.1, 1);              % base reaches ~0.6 V: transistor starts to conduct
        if ~isempty(j), tOn = (t(j) - ts50) * 1e9; end
        W.(sprintf('vb%d', k)) = vbase;
    end
    rows(k, :) = {loads{k,1}, loads{k,2}, fin, 100 * (pk - fin) / fin, 100 * (fin - min(v(after))) / fin, ...
        (t(i90) - t(i10)) * 1e9, (t(i50) - ts50) * 1e9, pk, tOn};
    W.(names{k}) = v;
end
res = cell2table(rows, 'VariableNames', {'ref', 'pin', 'final_V', 'overshoot_pct', 'ringback_pct', 'rise_ns', 't50_ns', 'peak_V', 'tBaseOn_ns'});
W.names = names; W.loads = loads; W.ts50 = ts50;

    function build_model()
    G = net_graph(board, net);
    if bdIsLoaded(mdl), close_system(mdl, 0); end
    ws = warning('off', 'Simulink:Engine:MdlFileShadowing'); cw = onCleanup(@() warning(ws));
    new_system(mdl);
    cnt = 0;
    nodePort = zeros(size(G.xy, 1), 1);
    % solver + source
    sc = blk('nesl_utility/Solver Configuration', {}); 
    vs = blk('fl_lib/Electrical/Electrical Sources/Controlled Voltage Source', {});
    sp = blk('nesl_utility/Simulink-PS Converter', {'Unit', 'V'});
    fw = blk('simulink/Sources/From Workspace', {'VariableName', 'vdrv', 'Interpolate', 'on'});
    add_line(mdl, [fw '/1'], [sp '/1']);
    connect(PH(sp).RConn(1), PH(vs).RConn(1));
    connect(PH(vs).RConn(2), gnd()); connect(PH(sc).RConn(1), PH(vs).RConn(2));
    ro = blk(lib.R, {'R', num2str(s.esp.Rout)});
    connect(PH(vs).LConn(1), PH(ro).LConn(1));
    dNode = G.pad.node(strcmp(G.pad.ref, drv{1}) & strcmp(G.pad.pin, drv{2}));
    attach(dNode, PH(ro).RConn(1));
    cp = blk(lib.C, {'c', num2str(s.esp.Cpin)}); attach(dNode, PH(cp).LConn(1)); connect(PH(cp).RConn(1), gnd());
    srcSense = sensor(PH(vs).LConn(1), 'vsrc'); %#ok<NASGU>
    sensor(PH(ro).RConn(1), 'vdrvpin');

    % transmission line as R-L-C sections
    rhoT = s.rho * (1 + s.alpha * (s.T - 20));
    for e = 1:size(G.E, 1)
        len = G.E(e, 3); w = G.E(e, 4);
        if len < 1e-6, nodePortMerge(G.E(e, 1), G.E(e, 2)); continue; end
        [Z0, ~, tpd] = microstrip(w, s.h, s.t, s.er);
        Lp = Z0 * tpd * 1e-12; Cp = tpd * 1e-12 / Z0;                             % H/mm, F/mm
        Rp = rhoT / (w * 1e-3 * s.t * 1e-3) * 1e-3;                               % ohm per mm
        nsec = max(1, ceil(len / s.segMax)); l = len / nsec;
        prev = 0;                                                                 % 0 = graph node e(1)
        for q = 1:nsec
            r = blk(lib.R, {'R', num2str(Rp * l, 6)});
            if prev == 0, attach(G.E(e, 1), PH(r).LConn(1)); else, connect(prev, PH(r).LConn(1)); end
            ind = blk(lib.L, {'l', num2str(Lp * l, 6)});
            connect(PH(r).RConn(1), PH(ind).LConn(1));
            c = blk(lib.C, {'c', num2str(Cp * l, 6)});
            connect(PH(ind).RConn(1), PH(c).LConn(1)); connect(PH(c).RConn(1), gnd());
            if q == nsec, attach(G.E(e, 2), PH(ind).RConn(1)); else, prev = PH(ind).RConn(1); end
        end
    end

    % loads
    for k = 1:size(loads, 1)
        nd = G.pad.node(strcmp(G.pad.ref, loads{k,1}) & strcmp(G.pad.pin, loads{k,2}));
        c = blk(lib.C, {'c', num2str(s.padC)}); attach(nd, PH(c).LConn(1)); connect(PH(c).RConn(1), gnd());
        switch loads{k,3}
            case 'bjt'
                r = blk(lib.R, {'R', num2str(s.fsync.R)}); attach(nd, PH(r).LConn(1));
                dd = blk('fl_lib/Electrical/Electrical Elements/Diode', {'Vf', num2str(s.fsync.Vf), 'Ron', num2str(s.fsync.Ron), 'Goff', '1e-9'});
                connect(PH(r).RConn(1), PH(dd).LConn(1)); connect(PH(dd).RConn(1), gnd());
                cb = blk(lib.C, {'c', num2str(s.fsync.Cbe)}); connect(PH(r).RConn(1), PH(cb).LConn(1)); connect(PH(cb).RConn(1), gnd());
                sensor(PH(r).RConn(1), sprintf('vb%d', k));
            case 'cmos'
                c2 = blk(lib.C, {'c', num2str(s.cmosC)}); attach(nd, PH(c2).LConn(1)); connect(PH(c2).RConn(1), gnd());
        end
        sensor(nodePort(nd), names{k});
    end
    set_param(mdl, 'Solver', 'ode23t', 'RelTol', '1e-5', 'AbsTol', '1e-7', 'MaxStep', num2str(min(tr/40, 2e-11)), ...
        'StopTime', num2str(40e-9), 'ReturnWorkspaceOutputs', 'on', 'SimscapeLogType', 'none');
    save_system(mdl, mdlFile);

    end
    function name = blk(libpath, prm)
        cnt = cnt + 1; name = sprintf('b%d', cnt);
        add_block(libpath, [mdl '/' name], 'Position', [200 + 120*mod(cnt, 12), 40 + 70*floor(cnt/12), 240 + 120*mod(cnt, 12), 80 + 70*floor(cnt/12)]);
        if ~isempty(prm), set_param([mdl '/' name], prm{:}); end
    end
    function connect(a, b), add_line(mdl, a, b, 'autorouting', 'off'); end
    function p = gnd()
        gref__ = blk('fl_lib/Electrical/Electrical Elements/Electrical Reference', {}); p = PH(gref__).LConn(1);
    end
    function attach(k, port)
        if nodePort(k) == 0, nodePort(k) = port; else, connect(nodePort(k), port); end
    end
    function p = sensor(port, var)
        vsn__ = blk('fl_lib/Electrical/Electrical Sensors/Voltage Sensor', {});
        connect(port, PH(vsn__).LConn(1)); connect(PH(vsn__).RConn(2), gnd());
        ps__ = blk('nesl_utility/PS-Simulink Converter', {'Unit', 'V'});
        connect(PH(vsn__).RConn(1), PH(ps__).LConn(1));
        tw__ = blk('simulink/Sinks/To Workspace', {'VariableName', var, 'SaveFormat', 'Timeseries'});
        add_line(mdl, [ps__ '/1'], [tw__ '/1']);
        p = port;
    end
    function nodePortMerge(a, b)
        if nodePort(a) && nodePort(b), connect(nodePort(a), nodePort(b));
        elseif nodePort(a), nodePort(b) = nodePort(a); elseif nodePort(b), nodePort(a) = nodePort(b); end
    end
end
