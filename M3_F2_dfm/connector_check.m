function [T, env] = connector_check(board, d, cand)
%CONNECTOR_CHECK  Does a J1-J4 connector candidate fit the footprint? (PRD FR-2.6, fab_spec note)
%   [T, env] = connector_check(board, d)          candidates from params_dfm
%   [T, env] = connector_check(board, d, cand)    cand: cell rows like d.candidates
%   env  the space the board leaves for one connector body (from the Gerber):
%        maxLen   longest body along the pin row without hitting the neighbour or crossing the edge
%        maxHalfDepth  half depth across the row (body centred on the pins) before reaching an M3 head
%   T    one row per candidate: pitch / pin-in-hole / recommended hole / body checks
%        ('ok', 'NO', or '?' when the datasheet value is still NaN)
if nargin < 3, cand = d.candidates; end
P = board.pads; H = board.holes; M = H(~H.plated, :);
Y = zeros(numel(d.cam.refs), 2); X = zeros(numel(d.cam.refs), 1);
for k = 1:numel(d.cam.refs)
    p = P(strcmp(P.ref, d.cam.refs{k}), :);
    Y(k, :) = [min(p.y) max(p.y)]; X(k) = mean(p.x);
end
[Y, ord] = sortrows(Y); X = X(ord);
gaps = Y(2:end, 1) - Y(1:end-1, 2);                  % pin-row to pin-row free length between connectors
edgeTop = Y(1, 1) - min(board.outline(:, 2)); edgeBot = max(board.outline(:, 2)) - Y(end, 2);
row = Y(1, 2) - Y(1, 1);                              % 7 x pitch
env.rowLen = row;
env.maxLen = row + 2 * min([gaps(:) / 2; edgeTop; edgeBot]);
headR = d.screwHeadDia / 2;
env.maxHalfDepth = min(abs(X(1) - M.x)) - headR;      % across the row toward the screw column
env.drill = d.cam.drill;
rows = cell(0, 7);
for k = 1:size(cand, 1)
    c = cand(k, :);
    pitchOK = mark(abs(c{2} - d.cam.pitch) < 0.01);
    if strcmp(c{5}, 'round'), diag = c{3}; else, diag = hypot(c{3}, c{4}); end
    need = diag + d.minPinClear;
    pinOK = mark(need <= d.cam.drill, need);
    if isnan(c{6}), recOK = '?';
    elseif d.cam.drill >= c{6} - 1e-6, recOK = sprintf('ok (board %+.2f mm)', d.cam.drill - c{6});
    else, recOK = sprintf('NO (board %+.2f mm)', d.cam.drill - c{6}); end
    lenOK = mark(c{7} <= env.maxLen, c{7});
    depOK = mark(c{8} / 2 <= env.maxHalfDepth, c{8});
    rows(end+1, :) = {c{1}, pitchOK, sprintf('diag %.2f + %.2f = %.2f mm -> %s', diag, d.minPinClear, need, pinOK), recOK, lenOK, depOK, c{9}}; %#ok<AGROW>
end
T = cell2table(rows, 'VariableNames', {'candidate', 'pitch', 'pinInHole', 'recommendedHole', 'bodyLength', 'bodyDepth', 'source'});
end

function s = mark(ok, v)
if nargin > 1 && isnan(v), s = '?'; return; end
if ok, s = 'ok'; else, s = 'NO'; end
end
