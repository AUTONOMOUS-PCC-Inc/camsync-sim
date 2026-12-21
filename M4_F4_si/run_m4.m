%RUN_M4  M4 - F4 electrical: impedance/delay/R per net (FR-4.1), GND coverage (FR-4.5),
%   IR drop (FR-4.2), line ringing in Simscape (FR-4.3), crosstalk estimate (FR-4.4).
p = params_board(); s = params_si();
out = fullfile(p.dir.M4, 'reports'); if ~exist(out, 'dir'), mkdir(out); end
S = load(p.boardMat); board = S.board;
res = struct();

%% FR-4.1 / 4.5
T = si_table(board, s); res.si = T;
[Zlo] = microstrip(0.25, s.h, s.t, s.erRange(2)); [Zhi] = microstrip(0.25, s.h, s.t, s.erRange(1));
fprintf('M4  0.25 mm line: Z0 %.1f ohm (%.1f-%.1f for er %.1f-%.1f), %.2f ps/mm\n', T.Z0_mean(strcmp(T.net, 'FSYNC')), Zlo, Zhi, s.erRange, T.Properties.UserData.tpd_025);
writetable(T, fullfile(out, 'm4_net_si.csv'));

%% FR-4.2 IR drop
R5 = ir_drop(board, s, '+5V', s.src5V, s.load5V);
R3 = ir_drop(board, s, '+3V3', s.src3V3, s.load3V3);
res.ir5 = R5.loads; res.ir3 = R3.loads;
res.irMax = [R5.maxDrop / s.vbus, R3.maxDrop / 3.3] * 100;
fprintf('M4  IR drop: +5V max %.2f mV (%.3f %% of %.2f V, %d mA), +3V3 max %.3f mV (%.4f %%)\n', ...
    R5.maxDrop*1e3, res.irMax(1), s.vbus, round(R5.totalI*1e3), R3.maxDrop*1e3, res.irMax(2));
writetable([R5.loads; R3.loads], fullfile(out, 'm4_ir_drop.csv'));

%% FR-4.3 ringing: FSYNC (4 transistor bases), PPS_3V3 (74AHCT125), GPRMC_TTL (MAX3232)
cases = {'FSYNC', {'U3', '4'}, {'R11','1','bjt'; 'R12','1','bjt'; 'R13','1','bjt'; 'R14','1','bjt'};
         'PPS_3V3', {'U3', '5'}, {'U1','2','cmos'};
         'GPRMC_TTL', {'U3', '10'}, {'U2','11','cmos'}};
ring = table(); wave = struct();
for c = 1:size(cases, 1)
    for it = 1:numel(s.esp.trSweep)
        tr = s.esp.trSweep(it);
        [r, W] = line_sim(board, s, cases{c,1}, cases{c,2}, cases{c,3}, tr, fullfile(p.dir.M4, sprintf('line_%s.slx', lower(cases{c,1}))), it == 1);
        r.net = repmat(cases(c,1), height(r), 1); r.tr_ns = repmat(tr*1e9, height(r), 1);
        ring = [ring; r]; %#ok<AGROW>
        if abs(tr - s.esp.tr) < 1e-12, wave.(cases{c,1}) = W; end
    end
end
ring = movevars(ring, {'net', 'tr_ns'}, 'Before', 1);
res.ring = ring; disp(ring(:, {'net', 'tr_ns', 'ref', 'final_V', 'overshoot_pct', 'ringback_pct', 'rise_ns', 't50_ns', 'tBaseOn_ns'}))
writetable(ring, fullfile(out, 'm4_ringing.csv'));
f = ring(strcmp(ring.net, 'FSYNC') & abs(ring.tr_ns - s.esp.tr*1e9) < 1e-9, :);
res.fsyncSpread_ns = max(f.t50_ns) - min(f.t50_ns);
res.baseOnSpread_ns = max(f.tBaseOn_ns) - min(f.tBaseOn_ns);
fprintf('M4  FSYNC (tr %.0f ns): arrival spread %.3f ns, base turn-on %.1f-%.1f ns (spread %.3f ns)\n', ...
    s.esp.tr*1e9, res.fsyncSpread_ns, min(f.tBaseOn_ns), max(f.tBaseOn_ns), res.baseOnSpread_ns);

%% FR-4.4
X = crosstalk(board, s, s.esp.tr); res.xtalk = X; disp(X)
writetable(X, fullfile(out, 'm4_crosstalk.csv'));

%% figures
W = wave.FSYNC;
fig = figure('Color', 'w', 'Visible', 'off', 'Position', [80 80 980 520]); try, theme(fig, 'light'); catch, end
tl = tiledlayout(fig, 1, 2, 'TileSpacing', 'compact');
ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
cl = lines(6);
plot(ax, W.t*1e9, W.vsrc, 'k:', 'DisplayName', 'source (ideal)');
plot(ax, W.t*1e9, W.vpin, 'k-', 'DisplayName', 'ESP32 pin');
for k = 1:numel(W.names), plot(ax, W.t*1e9, W.(W.names{k}), 'Color', cl(k,:), 'LineWidth', 1.2, 'DisplayName', [W.loads{k,1} ' pad']); end
xlim(ax, [0 20]); ylim(ax, [-0.4 4]); xlabel(ax, 'time [ns]'); ylabel(ax, 'V');
title(ax, sprintf('FSYNC line, ESP32 edge %.0f ns', s.esp.tr*1e9)); legend(ax, 'Location', 'southeast');
ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
for k = 1:numel(W.names), plot(ax, W.t*1e9, W.(sprintf('vb%d', k)), 'Color', cl(k,:), 'LineWidth', 1.2, 'DisplayName', ['Q base via ' W.loads{k,1}]); end
yline(ax, s.fsync.Vf - 0.1, '--', 'turn-on ~0.6 V');
xlim(ax, [0 40]); xlabel(ax, 'time [ns]'); ylabel(ax, 'V'); title(ax, 'Transistor bases (1 k + C_{be})');
legend(ax, 'Location', 'southeast');
exportgraphics(fig, fullfile(out, 'm4_fsync_waveforms.png'), 'Resolution', 140); close(fig)

fig = board_plot(board, 'Layer', 'both', 'Net', {'+5V'}, 'Visible', 'off'); ax = gca; hold(ax, 'on');
N = R5.node; sc = scatter(ax, N.x, N.y, 24, N.drop_V*1e3, 'filled'); cb = colorbar(ax); cb.Label.String = '+5V drop [mV]';
title(ax, sprintf('+5V IR drop, %d mA total (max %.2f mV)', round(R5.totalI*1e3), R5.maxDrop*1e3));
exportgraphics(fig, fullfile(out, 'm4_ir_drop_5v.png'), 'Resolution', 140); close(fig)

save(fullfile(out, 'm4_results.mat'), 'res');
