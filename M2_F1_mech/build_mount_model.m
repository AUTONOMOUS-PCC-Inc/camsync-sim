function mdl = build_mount_model(board, q, mode, file)
%BUILD_MOUNT_MODEL  Simscape Multibody model of the board on its stand-offs (FR-1.3, FR-1.6).
%   mdl = build_mount_model(board, q, mode, file)
%   mode 'bushing' : four Bushing Joints (stand-off stiffness/damping from q.mount)
%        'weld'    : one Weld Joint (rigid mounting, total reaction only)
%   Base excitation is applied as a time-varying gravity vector g(t) = g0 - a_base(t)
%   (equivalent to accelerating the base plate). Workspace variables used at run time:
%     vibA [3x1] amplitude of base acceleration (m/s^2), vibF frequency (Hz),
%     vibG0 [3x1] static gravity/acceleration offset (m/s^2)
%   Logged signals: F1..F4 stand-off forces (bushing) or Fw/Tw (weld), aJ1..aJ4 relative
%   acceleration of the camera connectors with respect to the base (m/s^2).
if nargin < 3, mode = 'bushing'; end
[~, mdl] = fileparts(file);
if bdIsLoaded(mdl), close_system(mdl, 0); end
ws = warning('off', 'Simulink:Engine:MdlFileShadowing'); cleanup = onCleanup(@() warning(ws));
new_system(mdl);   % rebuilt from scratch each time; the saved .slx is overwritten
A = board_assembly(board, q);
G = deck_geometry(board, q);
O = A.boardOrigin;                                        % board corner, bottom face (mm)
Cpcb = O + [board.size / 2, q.place.pcbThick / 2];        % board reference = plate centre (mm)

add = @(lib, name, pos) add_block(lib, [mdl '/' name], 'Position', pos);
PH = @(b) get_param([mdl '/' b], 'PortHandles');
L = @(a, b) add_line(mdl, a, b, 'autorouting', 'smart');

add('sm_lib/Frames and Transforms/World Frame', 'World', [30 200 70 240]);
add('sm_lib/Utilities/Mechanism Configuration', 'Mech', [30 300 70 340]);
add('nesl_utility/Solver Configuration', 'Solver', [30 400 70 440]);
set_param([mdl '/Mech'], 'UniformGravity', 'TimeVarying');
L(PH('World').RConn(1), PH('Mech').RConn(1)); L(PH('World').RConn(1), PH('Solver').RConn(1));

% gravity input g(t) = vibG0 + vibA*sin(2*pi*vibF*t)   (base acceleration a = -vibA*sin)
for i = 1:3
    add('simulink/Sources/Sine Wave', sprintf('g%d', i), [-260 60 + 50*i -230 90 + 50*i]);
    set_param(sprintf('%s/g%d', mdl, i), 'Amplitude', sprintf('vibA(%d)', i), 'Bias', sprintf('vibG0(%d)', i), ...
        'Frequency', '2*pi*vibF', 'SampleTime', '0');
end
add('simulink/Signal Routing/Mux', 'gMux', [-180 100 -175 250]); set_param([mdl '/gMux'], 'Inputs', '3');
for i = 1:3, add_line(mdl, sprintf('g%d/1', i), sprintf('gMux/%d', i)); end
add('nesl_utility/Simulink-PS Converter', 'gPS', [-140 160 -110 190]); set_param([mdl '/gPS'], 'Unit', 'm/s^2');
add_line(mdl, 'gMux/1', 'gPS/1');
L(PH('gPS').RConn(1), PH('Mech').LConn(1));

% board body: plate geometry, inertia of the whole assembly about its COM
add('sm_lib/Body Elements/Brick Solid', 'Board', [700 200 760 260]);
comRel = A.com * 1e3 - Cpcb;                              % mm, in board reference
I = A.inertia;
set_param([mdl '/Board'], 'BrickDimensions', mat2str([board.size q.place.pcbThick]), 'BrickDimensionsUnits', 'mm', ...
    'InertiaType', 'Custom', 'Mass', num2str(A.mass, 8), 'MassUnits', 'kg', ...
    'CenterOfMass', mat2str(comRel, 8), 'CenterOfMassUnits', 'mm', ...
    'MomentsOfInertia', mat2str([I(1,1) I(2,2) I(3,3)], 8), 'MomentsOfInertiaUnits', 'kg*m^2', ...
    'ProductsOfInertia', mat2str([I(2,3) I(3,1) I(1,2)], 8), 'ProductsOfInertiaUnits', 'kg*m^2', ...
    'GraphicDiffuseColor', '[0.15 0.55 0.25]');

hub = 'Board';
if strcmp(mode, 'weld')
    add('sm_lib/Frames and Transforms/Rigid Transform', 'T_w', [200 200 240 240]);
    set_param([mdl '/T_w'], 'TranslationMethod', 'Cartesian', 'TranslationCartesianOffset', mat2str(Cpcb), 'TranslationCartesianOffsetUnits', 'mm');
    add('sm_lib/Joints/Weld Joint', 'Weld', [400 190 460 250]);
    set_param([mdl '/Weld'], 'SenseTotalForce', 'on', 'SenseTotalTorque', 'on');
    L(PH('World').RConn(1), PH('T_w').LConn(1)); L(PH('T_w').RConn(1), PH('Weld').LConn(1));
    L(PH('Weld').RConn(1), PH(hub).RConn(1));
    logPS(PH('Weld').RConn(2), 'Fw', 'N', [520 300]); logPS(PH('Weld').RConn(3), 'Tw', 'N*m', [520 360]);
else
    mShare = A.mass / 4;
    cLat = 2 * q.mount.zeta * sqrt(q.mount.kLat * mShare);
    cAx = 2 * q.mount.zeta * sqrt(q.mount.kAxial * mShare);
    cRot = 2 * q.mount.zeta * sqrt(q.mount.kRot * max(diag(I)) / 4);
    for k = 1:size(G.holes, 1)
        nb = sprintf('Tb%d', k); nf = sprintf('Tf%d', k); nj = sprintf('S%d', k);
        y0 = 60 + 120 * k;
        add('sm_lib/Frames and Transforms/Rigid Transform', nb, [200 y0 240 y0 + 40]);
        set_param([mdl '/' nb], 'TranslationMethod', 'Cartesian', ...
            'TranslationCartesianOffset', mat2str([G.holes(k, :) q.place.standoff]), 'TranslationCartesianOffsetUnits', 'mm');
        add('sm_lib/Joints/Bushing Joint', nj, [330 y0 - 10 390 y0 + 50]);
        sp = {};
        for ax = {'Px', 'Py', 'Pz'}
            kk = q.mount.kLat; cc = cLat;
            if strcmp(ax{1}, 'Pz'), kk = q.mount.kAxial; cc = cAx; end
            sp = [sp, {[ax{1} 'SpringStiffness'], num2str(kk), [ax{1} 'SpringStiffnessUnits'], 'N/m', ...
                       [ax{1} 'DampingCoefficient'], num2str(cc), [ax{1} 'DampingCoefficientUnits'], 'N/(m/s)'}]; %#ok<AGROW>
        end
        for ax = {'Rx', 'Ry', 'Rz'}
            sp = [sp, {[ax{1} 'SpringStiffness'], num2str(q.mount.kRot), [ax{1} 'SpringStiffnessUnits'], 'N*m/rad', ...
                       [ax{1} 'DampingCoefficient'], num2str(cRot), [ax{1} 'DampingCoefficientUnits'], 'N*m/(rad/s)'}]; %#ok<AGROW>
        end
        set_param([mdl '/' nj], sp{:}, 'SenseTotalForce', 'on');
        add('sm_lib/Frames and Transforms/Rigid Transform', nf, [480 y0 520 y0 + 40]);
        set_param([mdl '/' nf], 'TranslationMethod', 'Cartesian', ...
            'TranslationCartesianOffset', mat2str([G.holes(k, :) - Cpcb(1:2), -q.place.pcbThick / 2]), ...
            'TranslationCartesianOffsetUnits', 'mm');
        L(PH('World').RConn(1), PH(nb).LConn(1)); L(PH(nb).RConn(1), PH(nj).LConn(1));
        L(PH(nj).RConn(1), PH(nf).RConn(1)); L(PH(nf).LConn(1), PH(hub).RConn(1));
        logPS(PH(nj).RConn(2), sprintf('F%d', k), 'N', [460 y0 + 60]);
    end
end

% camera connector accelerations relative to the base (World)
P = A.parts;
for k = 1:4
    r = P(strcmp(P.ref, sprintf('J%d', k)), :);
    cpos = [(r.X0 + r.X1) / 2, (r.Y0 + r.Y1) / 2, A.zTopPcb + r.h] - Cpcb;
    nt = sprintf('TJ%d', k); ns = sprintf('SJ%d', k);
    add('sm_lib/Frames and Transforms/Rigid Transform', nt, [900 60 + 110*k 940 100 + 110*k]);
    set_param([mdl '/' nt], 'TranslationMethod', 'Cartesian', 'TranslationCartesianOffset', mat2str(cpos), ...
        'TranslationCartesianOffsetUnits', 'mm');
    add('sm_lib/Frames and Transforms/Transform Sensor', ns, [1020 50 + 110*k 1080 110 + 110*k]);
    set_param([mdl '/' ns], 'MeasurementFrame', 'World', 'SenseXDDot', 'on', 'SenseYDDot', 'on', 'SenseZDDot', 'on');
    L(PH(hub).RConn(1), PH(nt).LConn(1));
    L(PH('World').RConn(1), PH(ns).LConn(1)); L(PH(nt).RConn(1), PH(ns).RConn(1));
    hs = PH(ns).RConn;
    add('simulink/Signal Routing/Mux', sprintf('mx%d', k), [1240 50 + 110*k 1245 110 + 110*k]);
    set_param(sprintf('%s/mx%d', mdl, k), 'Inputs', '3');
    for i = 1:3
        nps = sprintf('ps%d_%d', k, i);
        add('nesl_utility/PS-Simulink Converter', nps, [1140 40 + 110*k + 25*i 1170 55 + 110*k + 25*i]);
        set_param([mdl '/' nps], 'Unit', 'm/s^2');
        L(hs(1 + i), PH(nps).LConn(1));
        add_line(mdl, [nps '/1'], sprintf('mx%d/%d', k, i));
    end
    add('simulink/Sinks/To Workspace', sprintf('aJ%d', k), [1290 70 + 110*k 1350 90 + 110*k]);
    set_param(sprintf('%s/aJ%d', mdl, k), 'VariableName', sprintf('aJ%d', k), 'SaveFormat', 'Timeseries');
    add_line(mdl, sprintf('mx%d/1', k), sprintf('aJ%d/1', k));
end
set_param(mdl, 'Solver', 'ode23t', 'RelTol', '1e-5', 'MaxStep', '2e-5', 'StopTime', '0.1', ...
    'SimscapeLogType', 'none', 'ReturnWorkspaceOutputs', 'on');
save_system(mdl, file);

    function logPS(port, name, unit, pos)
        nps = ['ps_' name];
        add_block('nesl_utility/PS-Simulink Converter', [mdl '/' nps], 'Position', [pos pos + [30 20]]);
        set_param([mdl '/' nps], 'Unit', unit);
        add_line(mdl, port, PH(nps).LConn(1), 'autorouting', 'smart');
        add_block('simulink/Sinks/To Workspace', [mdl '/' name], 'Position', [pos + [60 0] pos + [120 20]]);
        set_param([mdl '/' name], 'VariableName', name, 'SaveFormat', 'Timeseries');
        add_line(mdl, [nps '/1'], [name '/1']);
    end
end
