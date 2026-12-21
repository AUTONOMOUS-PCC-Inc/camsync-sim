function R = check_dfm(board, d)
%CHECK_DFM  FR-2.6: compare the Gerber geometry with the fabrication limits in params_dfm.
%   R.summary   item / limit / measured / pass
%   R.gaps      closest different-net copper pairs (both layers), R.violations subset below limit
%   R.annular   plated holes with their pad and annular ring
%   R.cam       J1-J4 pitch / drill / pad / annular per pin
%   R.mount     nearest copper to each M3 hole, R.edge nearest copper to the board edge
if nargin < 2, d = params_dfm(); end
rows = {};
add = @(item, lim, meas, ok, note) {item, lim, meas, logical(ok), note};

%% track widths
T = board.tracks; T = T(~isnan(T.width), :);
isP = ismember(T.net, d.powerNets);
wS = min(T.width(~isP)); wP = min(T.width(isP));
rows(end+1, :) = add('signal track width', sprintf('>= %.2f mm', d.minTrackSignal), sprintf('%.3f mm', wS), wS >= d.minTrackSignal - 1e-6, '');
rows(end+1, :) = add('power track width (+5V, +3V3)', sprintf('>= %.2f mm', d.minTrackPower), sprintf('%.3f mm', wP), wP >= d.minTrackPower - 1e-6, '');

%% copper-to-copper clearance, both layers
G = table();
for L = {'F_Cu', 'B_Cu'}
    O = copper_objects(board, L{1});
    n = numel(O); B = reshape([O.box], 4, [])';
    net = {O.net};
    nc = strcmp(net, 'N/C') | cellfun(@isempty, net);
    for i = 1:n
        for j = i+1:n
            if ~nc(i) && ~nc(j) && strcmp(net{i}, net{j}), continue; end
            if nc(i) && nc(j) && strcmp(O(i).ref, O(j).ref) && strcmp(O(i).pin, O(j).pin), continue; end
            if B(i,1) > B(j,3) + 1 || B(j,1) > B(i,3) + 1 || B(i,2) > B(j,4) + 1 || B(j,2) > B(i,4) + 1, continue; end
            [g, ov] = poly_distance(O(i).poly, O(j).poly);
            reg = strcmp(O(i).kind, 'region') || strcmp(O(j).kind, 'region');
            lim = d.minGap; if reg, lim = d.minGapRegion; end
            G = [G; {L{1}, O(i).kind, desc(O(i)), O(j).kind, desc(O(j)), g, lim, ov}]; %#ok<AGROW>
        end
    end
end
G.Properties.VariableNames = {'layer', 'kindA', 'objA', 'kindB', 'objB', 'gap', 'limit', 'overlap'};
G = sortrows(G, 'gap');
R.gaps = G;
R.violations = G(G.gap < G.limit - d.tol, :);
sel = G(G.limit == d.minGap, :);  r1 = sel(1, :);
sel2 = G(G.limit == d.minGapRegion, :); r2 = sel2(1, :);
rows(end+1, :) = add('copper gap, track/pad/via', sprintf('>= %.2f mm', d.minGap), sprintf('%.3f mm', r1.gap), r1.gap >= d.minGap - d.tol, [r1.objA{1} ' / ' r1.objB{1}]);
rows(end+1, :) = add('copper gap to pour (region)', sprintf('>= %.2f mm', d.minGapRegion), sprintf('%.3f mm', r2.gap), r2.gap >= d.minGapRegion - d.tol, [r2.objA{1} ' / ' r2.objB{1}]);

%% drills and annular rings
H = board.holes;
dz = unique(round(H.dia(H.plated), 3))';
rows(end+1, :) = add('plated drill sizes', mat2str(d.drillSet), mat2str(dz), isequal(dz, d.drillSet), '');
P = board.pads;
F = board.layers.F_Cu.flashes; V = F(strcmp(F.func, 'ViaPad'), :);
codes = [board.layers.F_Cu.apertures.code];
Hp = H(H.plated, :); m = height(Hp);
padMin = nan(m, 1); what = cell(m, 1);
for k = 1:m
    i = find(hypot(P.x - Hp.x(k), P.y - Hp.y(k)) < 0.01, 1);
    if ~isempty(i)
        padMin(k) = min(P.sx(i), P.sy(i)); what{k} = sprintf('%s-%s', P.ref{i}, P.pin{i});
    else
        i = find(hypot(V.x - Hp.x(k), V.y - Hp.y(k)) < 0.01, 1);
        a = board.layers.F_Cu.apertures(codes == V.code(i)); padMin(k) = a.params(1); what{k} = ['via ' V.net{i}];
    end
end
ann = (padMin - Hp.dia) / 2;
R.annular = table(what, Hp.x, Hp.y, Hp.dia, padMin, ann, 'VariableNames', {'pad', 'x', 'y', 'drill', 'padMin', 'annular'});
R.annular = sortrows(R.annular, 'annular');
isVia = startsWith(what, 'via');
rows(end+1, :) = add('via pad / drill', sprintf('%.2f / %.2f mm', d.viaPad, d.viaDrill), ...
    sprintf('%.2f / %.2f mm', max(padMin(isVia)), max(Hp.dia(isVia))), all(abs(padMin(isVia) - d.viaPad) < 1e-6 & abs(Hp.dia(isVia) - d.viaDrill) < 1e-6), sprintf('%d vias', sum(isVia)));
aV = min(ann(isVia)); aP = min(ann(~isVia)); wP = what(~isVia); wP = wP(ann(~isVia) == aP);
rows(end+1, :) = add('annular ring, vias', sprintf('>= %.2f mm', d.minAnnular), sprintf('%.3f mm', aV), aV >= d.minAnnular - 1e-6, '');
rows(end+1, :) = add('annular ring, component pads', sprintf('>= %.2f mm', d.minAnnularPad), sprintf('%.3f mm', aP), aP >= d.minAnnularPad - 1e-6, ...
    sprintf('%s (%d pads at the minimum)', strjoin(unique(regexprep(wP, '-\d+$', ''))', ' '), numel(wP)));
% drill web
web = inf; xy = [H.x H.y]; r = H.dia / 2;
for i = 1:height(H) - 1
    w = hypot(xy(i+1:end, 1) - xy(i, 1), xy(i+1:end, 2) - xy(i, 2)) - r(i) - r(i+1:end);
    web = min([web; w]);
end
rows(end+1, :) = add('drill-to-drill web', sprintf('>= %.2f mm', d.minHoleWeb), sprintf('%.3f mm', web), web >= d.minHoleWeb, '');

%% camera connectors J1-J4
C = table();
for k = 1:numel(d.cam.refs)
    p = sortrows(P(strcmp(P.ref, d.cam.refs{k}), :), 'pinNum');
    pitch = hypot(diff(p.x), diff(p.y));
    dr = arrayfun(@(i) H.dia(find(hypot(H.x - p.x(i), H.y - p.y(i)) < 0.01, 1)), 1:height(p))';
    C = [C; table(repmat(d.cam.refs(k), height(p), 1), p.pinNum, p.x, p.y, [NaN; pitch], dr, min(p.sx, p.sy), (min(p.sx, p.sy) - dr) / 2, p.net, ...
        'VariableNames', {'ref', 'pin', 'x', 'y', 'pitch', 'drill', 'pad', 'annular', 'net'})]; %#ok<AGROW>
end
R.cam = C;
pp = C.pitch(~isnan(C.pitch));
rows(end+1, :) = add('J1-J4 pitch', sprintf('%.2f mm', d.cam.pitch), sprintf('%.3f - %.3f mm', min(pp), max(pp)), all(abs(pp - d.cam.pitch) < 0.01), '');
rows(end+1, :) = add('J1-J4 drill', sprintf('%.2f mm', d.cam.drill), mat2str(unique(C.drill)'), all(abs(C.drill - d.cam.drill) < 1e-6), sprintf('%d holes', height(C)));
rows(end+1, :) = add('J1-J4 pad / annular', sprintf('%.2f / %.2f mm', d.cam.pad, d.cam.annular), sprintf('%.2f / %.3f mm', min(C.pad), min(C.annular)), all(abs(C.pad - d.cam.pad) < 1e-6) && min(C.annular) >= d.cam.annular - 1e-6, '');
pin1top = all(arrayfun(@(k) C.y(strcmp(C.ref, d.cam.refs{k}) & C.pin == 1) == min(C.y(strcmp(C.ref, d.cam.refs{k}))), 1:4));
rows(end+1, :) = add('J1-J4 pin 1 toward small y', 'all four', string(pin1top), pin1top, 'fab_spec [assembly]');
nc56 = all(strcmp(C.net(C.pin == 5 | C.pin == 6), 'N/C'));
rows(end+1, :) = add('J1-J4 pins 5, 6 unconnected', 'N/C', string(nc56), nc56, 'camera Line2/Line3, 3.3 V non-isolated');

%% mounting holes: copper under the screw head, copper to board edge
M = H(~H.plated, :);
allO = [copper_objects(board, 'F_Cu'), copper_objects(board, 'B_Cu')];
mrows = cell(0, 5);
for k = 1:height(M)
    best = inf; bn = ''; bl = '';
    for o = 1:numel(allO)
        b = allO(o).box;
        if M.x(k) < b(1) - 6 || M.x(k) > b(3) + 6 || M.y(k) < b(2) - 6 || M.y(k) > b(4) + 6, continue; end
        dd = min(hypot(allO(o).poly(:,1) - M.x(k), allO(o).poly(:,2) - M.y(k)));
        if inpolygon(M.x(k), M.y(k), allO(o).poly(:,1), allO(o).poly(:,2)), dd = 0; end
        if dd < best, best = dd; bn = allO(o).net; bl = allO(o).kind; end
    end
    mrows(end+1, :) = {M.x(k), M.y(k), best, bn, bl}; %#ok<AGROW>
end
R.mount = cell2table(mrows, 'VariableNames', {'x', 'y', 'nearestCopper', 'net', 'kind'});
headR = d.screwHeadDia / 2;
okM = all(R.mount.nearestCopper >= headR | strcmp(R.mount.net, 'GND'));
rows(end+1, :) = add('copper under M3 head (non-GND)', sprintf('none within R %.1f mm', headR), sprintf('nearest %.2f mm (%s)', min(R.mount.nearestCopper), R.mount.net{find(R.mount.nearestCopper == min(R.mount.nearestCopper), 1)}), okM, 'GND contact would tie GND to the standoff');
ol = board.outline; e = inf; en = '';
for o = 1:numel(allO)
    P2 = allO(o).poly;
    dd = min(min(P2(:,1) - min(ol(:,1))), min(max(ol(:,1)) - P2(:,1)));
    dd = min([dd, min(P2(:,2) - min(ol(:,2))), min(max(ol(:,2)) - P2(:,2))]);
    if dd < e, e = dd; en = [allO(o).kind ' ' allO(o).net]; end
end
R.edge = struct('gap', e, 'object', en);
rows(end+1, :) = add('copper to board edge', sprintf('>= %.2f mm', d.minEdgeGap), sprintf('%.3f mm', e), e >= d.minEdgeGap, en);

R.summary = cell2table(rows, 'VariableNames', {'item', 'limit', 'measured', 'pass', 'note'});
R.allPass = all(R.summary.pass);
end

function s = desc(o)
switch o.kind
    case 'pad', s = sprintf('%s-%s (%s)', o.ref, o.pin, o.net);
    case 'via', s = sprintf('via (%s)', o.net);
    case 'track', s = sprintf('track %.2f (%s)', o.width, o.net);
    otherwise, s = sprintf('pour (%s)', o.net);
end
end
