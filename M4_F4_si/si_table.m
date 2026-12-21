function S = si_table(board, s)
%SI_TABLE  FR-4.1 / FR-4.5: per-net impedance, delay, DC resistance and ground-plane coverage.
%   Coverage = share of the track length that has GND pour on the opposite layer under it.
T = board.tracks(~ismember(board.tracks.net, {'GND', ''}) & ~isnan(board.tracks.width), :);
nets = unique(T.net);
gnd.F_Cu = board.layers.F_Cu.regions(strcmp({board.layers.F_Cu.regions.net}, 'GND'));
gnd.B_Cu = board.layers.B_Cu.regions(strcmp({board.layers.B_Cu.regions.net}, 'GND'));
opp = struct('F_Cu', 'B_Cu', 'B_Cu', 'F_Cu');
rhoT = s.rho * (1 + s.alpha * (s.T - 20));
rows = cell(0, 11);
[Zn, ~, tn] = microstrip(0.25, s.h, s.t, s.er);
for k = 1:numel(nets)
    t = T(strcmp(T.net, nets{k}), :);
    L = sum(t.len); w = unique(round(t.width, 3))';
    Z = zeros(height(t), 1); tp = Z; cov = Z;
    for i = 1:height(t)
        [Z(i), ~, tp(i)] = microstrip(t.width(i), s.h, s.t, s.er);
        R = gnd.(opp.(t.layer{i}));
        np = max(2, ceil(t.len(i) / 0.5));
        px = linspace(t.x1(i), t.x2(i), np)'; py = linspace(t.y1(i), t.y2(i), np)';
        in = false(np, 1);
        for r = 1:numel(R), in = in | inpolygon(px, py, R(r).poly(:,1), R(r).poly(:,2)); end
        cov(i) = mean(in);
    end
    Rdc = sum(rhoT * t.len * 1e-3 ./ (t.width * 1e-3 * s.t * 1e-3));
    rows(end+1, :) = {nets{k}, L, sum(t.len(strcmp(t.layer, 'B_Cu'))), mat2str(w), ...
        sum(Z .* t.len) / L, min(Z), max(Z), sum(tp .* t.len), Rdc * 1e3, 100 * sum(cov .* t.len) / L, sum((1 - cov) .* t.len)}; %#ok<AGROW>
end
S = cell2table(rows, 'VariableNames', {'net', 'len_mm', 'lenB_mm', 'widths', 'Z0_mean', 'Z0_min', 'Z0_max', 'delay_ps', 'Rdc_mOhm', 'gndCover_pct', 'noRef_mm'});
S = sortrows(S, 'len_mm', 'descend');
S.Properties.UserData = struct('Z0_025', Zn, 'tpd_025', tn);
end
