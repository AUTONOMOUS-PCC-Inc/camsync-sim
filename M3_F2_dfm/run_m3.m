%RUN_M3  M3 - fabrication checks (FR-2.6), connector fit (fab_spec note), macro-free Gerbers (FR-2.8).
p = params_board(); d = params_dfm();
out = fullfile(p.dir.M3, 'reports'); if ~exist(out, 'dir'), mkdir(out); end
S = load(p.boardMat); board = S.board;

t0 = tic;
R = check_dfm(board, d);
fprintf('M3  fabrication checks: %d / %d pass  (%.1f s)\n', sum(R.summary.pass), height(R.summary), toc(t0));
disp(R.summary(:, {'item', 'limit', 'measured', 'pass'}))
writetable(R.summary, fullfile(out, 'm3_summary.csv'));
writetable(R.gaps(1:min(60, height(R.gaps)), :), fullfile(out, 'm3_closest_gaps.csv'));
writetable(R.annular, fullfile(out, 'm3_annular.csv'));
writetable(R.cam, fullfile(out, 'm3_cam_connectors.csv'));
writetable(R.mount, fullfile(out, 'm3_mount_holes.csv'));

[T, env] = connector_check(board, d);
fprintf('M3  J1-J4 envelope: body length <= %.1f mm, half depth <= %.2f mm (to M3 head)\n', env.maxLen, env.maxHalfDepth);
disp(T(:, 1:6))
writetable(T, fullfile(out, 'm3_connector_candidates.csv'));

% FR-2.8 macro-free copper layers + round-trip check with our own reader
sd = fullfile(out, 'simplified'); if ~exist(sd, 'dir'), mkdir(sd); end
simp = struct();
for L = {'F_Cu', 'B_Cu'}
    src = board.layers.(L{1}).file; [~, nm, ex] = fileparts(src);
    dst = fullfile(sd, [nm ex]);
    info = gerber_simplify(src, dst);
    G0 = gerber_read(src); G1 = gerber_read(dst);
    simp.(L{1}) = struct('converted', info.macroFlashes, 'flashesBefore', height(G0.flashes), 'flashesAfter', height(G1.flashes), ...
        'regionsBefore', numel(G0.regions), 'regionsAfter', numel(G1.regions), 'macrosLeft', any(strcmp({G1.apertures.type}, 'RoundRect')));
    fprintf('M3  %s: %d RoundRect flashes -> regions, flashes %d -> %d, regions %d -> %d\n', L{1}, info.macroFlashes, ...
        height(G0.flashes), height(G1.flashes), numel(G0.regions), numel(G1.regions));
end

% figure: closest gaps on the board
fig = board_plot(board, 'Layer', 'F_Cu', 'Labels', true, 'Visible', 'off');
ax = gca; hold(ax, 'on');
H = board.holes(~board.holes.plated, :);
th = linspace(0, 2*pi, 60);
for k = 1:height(H), plot(ax, H.x(k) + d.screwHeadDia/2*cos(th), H.y(k) + d.screwHeadDia/2*sin(th), 'r--', 'LineWidth', 1); end
title(ax, 'M3 - F_Cu with M3 screw-head circles (red dashed)', 'Interpreter', 'none');
exportgraphics(fig, fullfile(out, 'm3_mount_keepout.png'), 'Resolution', 140); close(fig)

save(fullfile(out, 'm3_results.mat'), 'R', 'T', 'env', 'simp');
