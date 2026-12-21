function X = crosstalk(board, s, tr)
%CROSSTALK  FR-4.4 rule-of-thumb near-end crosstalk for the parallel runs found in M1.
%   NEXT_sat = 1 / (1 + (D/H)^2), D centre spacing, H height over the plane; scaled by the coupled
%   length over the saturation length tr / (2 tpd) when the run is shorter than that.
C = board.coupling;
[~, ~, tpd] = microstrip(0.25, s.h, s.t, s.er);
Lsat = tr * 1e12 / (2 * tpd);                         % mm
rows = cell(height(C), 7);
for k = 1:height(C)
    wA = mode(board.tracks.width(strcmp(board.tracks.net, C.netA{k})));
    wB = mode(board.tracks.width(strcmp(board.tracks.net, C.netB{k})));
    D = C.minGap(k) + (wA + wB) / 2;
    nsat = 1 / (1 + (D / s.h)^2);
    k_eff = nsat * min(1, C.coupledLen(k) / Lsat);
    quiet = ismember(C.netA{k}, {'+5V', '+3V3'}) || ismember(C.netB{k}, {'+5V', '+3V3'});
    rows(k, :) = {C.netA{k}, C.netB{k}, C.coupledLen(k), D, 100 * nsat, 100 * k_eff, quiet};
end
X = cell2table(rows, 'VariableNames', {'netA', 'netB', 'coupled_mm', 'D_mm', 'NEXTsat_pct', 'NEXT_pct', 'involvesDCnet'});
X.Properties.UserData = struct('Lsat_mm', Lsat, 'tr', tr);
end
