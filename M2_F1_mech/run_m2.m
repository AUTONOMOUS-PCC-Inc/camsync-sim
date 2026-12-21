%RUN_M2  M2 - F1 mechanics: mass properties, cyberdeck clearance, stand-off loads, vibration.
%   FR-1.1 1.2 1.3 1.4 1.6 1.9 1.10 (PRD v0.4). Results -> reports/ and reports/m2_results.mat
p = params_board(); q = params_mech();
out = fullfile(p.dir.M2, 'reports'); if ~exist(out, 'dir'), mkdir(out); end
S = load(p.boardMat); board = S.board;
res = struct();

%% FR-1.1 / 1.4 mass properties
A = board_assembly(board, q);
res.mass = A.mass; res.pcbMass = A.pcbMass; res.com_mm = A.com * 1e3; res.inertia = A.inertia;
fprintf('M2  assembly mass %.1f g (bare PCB + copper %.1f g), COM [%.1f %.1f %.1f] mm (deck)\n', ...
    A.mass*1e3, A.pcbMass*1e3, res.com_mm);
writetable(A.parts(:, {'ref', 'type', 'h', 'mass', 'X0', 'Y0', 'X1', 'Y1', 'Ztop'}), fullfile(out, 'm2_parts.csv'));

%% FR-1.9 / 1.10 clearance in the cyberdeck
R = clearance_check(board, q);
res.clearance = R;
writetable(R.table, fullfile(out, 'm2_clearance.csv'));
disp(R.table)
fprintf('M2  reply check: reported top %.1f vs box bottom %.1f -> %.1f mm (but J1-J4 are %.0f mm away from the box in plan)\n', ...
    R.reported.topZ, R.reported.boxBottom, R.reported.gap, R.table.camToBoxPlan(1));
%% confirmed 3D model (STEP 2026-12-14): interference with every solid, dummy-board check
I = step_interference(board, q);
res.step = I;
writetable(I.near, fullfile(out, 'm2_step_near.csv'));
writetable(I.dummy, fullfile(out, 'm2_step_dummy.csv'));
disp(I.near(1:min(12, height(I.near)), :)); disp(I.dummy)
fprintf('M2  STEP: nearest solid %.1f mm; LiDAR box body %.1f mm from %s, ear %.1f mm from %s\n', ...
    I.minGap, I.bodyGap, I.bodyNearest, I.earGap, I.earNearest);
fprintf('M2  placement from STEP: board corner X %.2f Y %.2f, %.2f mm to the partition (manual estimate was %.0f)\n', ...
    q.place.boardX0, q.place.boardY0, q.place.gapToWall, q.old.gapToWall);
plot_deck3d(board, q, q.plug.top(1), fullfile(out, 'm2_deck3d_header.png'));
plot_deck3d(board, q, q.plug.top(end), fullfile(out, 'm2_deck3d_plug.png')); close all

%% FR-1.3 models
fB = fullfile(p.dir.M2, 'camsync_mount.slx'); fW = fullfile(p.dir.M2, 'camsync_mount_weld.slx');
mB = build_mount_model(board, q, 'bushing', fB);
mW = build_mount_model(board, q, 'weld', fW);
g = 9.80665;
last = @(ts) reshape(ts.Data(:, :, end), 1, []);
runSim = @(mdl, A3, f, g0, T, h) sim(Simulink.SimulationInput(mdl) ...
    .setVariable('vibA', A3).setVariable('vibF', f).setVariable('vibG0', g0) ...
    .setModelParameter('StopTime', num2str(T), 'MaxStep', num2str(h)));

%% static load cases (gravity + 1 g quasi-static acceleration)
cases = {'1 g down', [0;0;-g]; '+1 g X (along deck)', [-g;0;-g]; '+1 g Y (across deck)', [0;-g;-g]; '3 g down (bump)', [0;0;-3*g]};
rows = cell(0, 7);
for c = 1:size(cases, 1)
    o = runSim(mB, [0;0;0], 1, cases{c, 2}, 0.05, 5e-5);
    F = zeros(4, 3); for k = 1:4, F(k, :) = last(o.(sprintf('F%d', k))); end
    rows(end+1, :) = {cases{c, 1}, norm(F(1, :)), norm(F(2, :)), norm(F(3, :)), norm(F(4, :)), max(abs(F(:, 3))), max(hypot(F(:, 1), F(:, 2)))}; %#ok<AGROW>
end
res.static = cell2table(rows, 'VariableNames', {'case', 'S1_N', 'S2_N', 'S3_N', 'S4_N', 'maxAxial_N', 'maxShear_N'});
disp(res.static)
o = runSim(mW, [0;0;0], 1, [0;0;-g], 0.05, 5e-5);
res.weldTotal = last(o.Fw);
fprintf('M2  weld mode total reaction [%.3f %.3f %.3f] N  (M g = %.3f N)\n', res.weldTotal, A.mass*g);
writetable(res.static, fullfile(out, 'm2_static.csv'));

%% FR-1.6 sine dwell, 1 g base acceleration, vertical and along X
[fn, ~] = mount_modes(board, q); res.fn = fn;
fprintf('M2  rigid-board modes on stand-offs: %s Hz\n', mat2str(round(fn'), 6));
rows = cell(0, 6);
for ax = [3 1]
    for f = q.vib.freqs
        A3 = zeros(3, 1); A3(ax) = q.vib.levels_g * g;
        T = max(0.06, 8 / f); h = min(5e-5, 1 / (60 * f));
        o = runSim(mB, A3, f, [0;0;-g], T, h);
        t = o.aJ1.Time; keep = t > T - 3 / f;
        aB = -A3(ax) * sin(2*pi*f*t(keep));                      % base acceleration
        Tr = zeros(1, 4);
        for k = 1:4
            ar = o.(sprintf('aJ%d', k)).Data(keep, ax);
            Tr(k) = (max(aB + ar) - min(aB + ar)) / (2 * A3(ax));
        end
        Fz = zeros(1, 4);
        for k = 1:4
            d = squeeze(o.(sprintf('F%d', k)).Data); d = d(:, keep);
            Fz(k) = max(vecnorm(d - mean(d, 2)));
        end
        rows(end+1, :) = {char('X' * (ax == 1) + 'Z' * (ax == 3)), f, mean(Tr), max(Tr), max(Fz), T}; %#ok<AGROW>
    end
end
res.dwell = cell2table(rows, 'VariableNames', {'axis', 'f_Hz', 'T_mean', 'T_max', 'dynForceAmp_N', 'simTime_s'});
disp(res.dwell)
writetable(res.dwell, fullfile(out, 'm2_dwell.csv'));

%% transmissibility figure: simulation vs single-DOF curve at the matching mode
fig = figure('Color', 'w', 'Visible', 'off', 'Position', [80 80 760 460]); try, theme(fig, 'light'); catch, end
ax = axes(fig); hold(ax, 'on'); grid(ax, 'on'); set(ax, 'XScale', 'log', 'YScale', 'log');
ff = logspace(0, 4, 400); z = q.mount.zeta;
[~, iz] = min(abs(fn - sqrt(4*q.mount.kAxial/A.mass)/(2*pi))); fz = fn(iz);
sdof = @(f0) sqrt(1 + (2*z*ff/f0).^2) ./ sqrt((1 - (ff/f0).^2).^2 + (2*z*ff/f0).^2);
plot(ax, ff, sdof(fz), '-', 'Color', [0.2 0.4 0.8]);
dz = res.dwell(strcmp(res.dwell.axis, 'Z'), :); dx = res.dwell(strcmp(res.dwell.axis, 'X'), :);
plot(ax, dz.f_Hz, dz.T_max, 'o', 'MarkerFaceColor', [0.2 0.4 0.8], 'Color', [0.2 0.4 0.8]);
plot(ax, dx.f_Hz, dx.T_max, 's', 'MarkerFaceColor', [0.85 0.4 0.1], 'Color', [0.85 0.4 0.1]);
xlabel(ax, 'base excitation frequency [Hz]'); ylabel(ax, 'connector / base acceleration');
legend(ax, sprintf('1-DOF, vertical mode %.0f Hz, \\zeta = %.2f', fz, z), 'Simscape, vertical (Z)', 'Simscape, along deck (X)', 'Location', 'northwest');
title(ax, 'Board on 12 mm stand-offs - transmissibility to J1-J4');
exportgraphics(fig, fullfile(out, 'm2_transmissibility.png'), 'Resolution', 140); close(fig)

save(fullfile(out, 'm2_results.mat'), 'res');
