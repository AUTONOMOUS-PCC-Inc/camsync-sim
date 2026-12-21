function board = build_board(gerberDir, outFile)
%BUILD_BOARD  Read a KiCad Gerber X2 + Excellon set and build the board data model.
%   board = build_board(gerberDir)            % returns the model
%   board = build_board(gerberDir, outFile)   % also saves it (board.mat)
%
%   Board frame: x right, y DOWN, millimetres (same as KiCad PCB editor).
%   Fields:
%     .source       folder, file list, read time
%     .stackup      from the .gbrjob file
%     .outline      closed polygon (Nx2) from Edge_Cuts, .size [w h]
%     .layers       F_Cu, B_Cu, F_Mask, B_Mask, F_Silk, B_Silk, Edge (raw gerber_read output)
%     .pads         table: ref pin pinName net x y side shape sx sy
%     .components   table: ref nPads xmin ymin xmax ymax xc yc
%     .nets         table: net nPads lenF lenB len widths nVias
%     .vias         table: x y net
%     .holes        table: x y dia plated func
%     .coupling     table: netA netB layer coupledLen minGap   (parallel runs, gap <= 1 mm)

if nargin < 1 || isempty(gerberDir)
    p = params_board(); gerberDir = p.gerberDir;
end
job = dir(fullfile(gerberDir, '*.gbrjob'));
assert(~isempty(job), 'build_board:nojob', 'No .gbrjob file in %s', gerberDir);
J = jsondecode(fileread(fullfile(gerberDir, job(1).name)));

% ---- layers named by FileFunction ----
names = struct('Copper_L1_Top', 'F_Cu', 'Copper_L2_Bot', 'B_Cu', 'SolderMask_Top', 'F_Mask', ...
               'SolderMask_Bot', 'B_Mask', 'Legend_Top', 'F_Silk', 'Legend_Bot', 'B_Silk', 'Profile', 'Edge');
layers = struct();
files = {};
for k = 1:numel(J.FilesAttributes)
    fa = J.FilesAttributes(k);
    key = regexprep(fa.FileFunction, '[^A-Za-z0-9]+', '_');
    key = regexprep(key, '_(NP|P)$', '');
    if startsWith(key, 'Profile'), key = 'Profile'; end
    if ~isfield(names, key), continue; end
    f = fullfile(gerberDir, fa.Path);
    layers.(names.(key)) = gerber_read(f);
    files{end+1} = fa.Path; %#ok<AGROW>
end
assert(isfield(layers, 'F_Cu') && isfield(layers, 'B_Cu') && isfield(layers, 'Edge'), ...
    'build_board:layers', 'Copper or Edge_Cuts layer missing');

% ---- drills ----
drl = dir(fullfile(gerberDir, '*.drl'));
holes = table();
for k = 1:numel(drl)
    D = drill_read(fullfile(gerberDir, drl(k).name));
    h = D.holes; h.plated = repmat(D.plated, height(h), 1);
    holes = [holes; h(:, {'x', 'y', 'dia', 'plated', 'func'})]; %#ok<AGROW>
    files{end+1} = drl(k).name; %#ok<AGROW>
end

% ---- outline ----
E = layers.Edge.tracks;
outline = chainSegments([E.x1 E.y1 E.x2 E.y2]);
sz = max(outline) - min(outline);

% ---- pads (component pads on both copper layers) ----
pads = padTable(layers.F_Cu, 'F', 'F_Cu'); pads = [pads; padTable(layers.B_Cu, 'B', 'B_Cu')];
key = strcat(pads.ref, '|', pads.pin);
[~, ia, ic] = unique(key, 'stable');
side = repmat({''}, numel(ia), 1);
for k = 1:numel(ia)
    s = unique(pads.side(ic == k));
    if numel(s) > 1, side{k} = 'both'; else, side{k} = s{1}; end
end
nmis = 0;
for k = 1:numel(ia)
    nn = unique(pads.net(ic == k));
    if numel(nn) > 1, nmis = nmis + 1; end
end
assert(nmis == 0, 'build_board:netmismatch', '%d pads have different nets on F and B copper', nmis);
pads = pads(ia, :); pads.side = side;
pads = sortrows(pads, {'ref', 'pinNum'});

% ---- components ----
[refs, ~, ir] = unique(pads.ref);
nP = accumarray(ir, 1);
cx = accumarray(ir, pads.x, [], @mean); cy = accumarray(ir, pads.y, [], @mean);
x0 = accumarray(ir, pads.x - pads.sx/2, [], @min); x1 = accumarray(ir, pads.x + pads.sx/2, [], @max);
y0 = accumarray(ir, pads.y - pads.sy/2, [], @min); y1 = accumarray(ir, pads.y + pads.sy/2, [], @max);
components = table(refs, nP, x0, y0, x1, y1, cx, cy, ...
    'VariableNames', {'ref', 'nPads', 'xmin', 'ymin', 'xmax', 'ymax', 'xc', 'yc'});
components = sortrows(components, 'ref');

% ---- vias ----
vF = layers.F_Cu.flashes(strcmp(layers.F_Cu.flashes.func, 'ViaPad'), :);
vias = table(vF.x, vF.y, vF.net, 'VariableNames', {'x', 'y', 'net'});

% ---- tracks and nets ----
TF = layers.F_Cu.tracks; TF.layer = repmat({'F_Cu'}, height(TF), 1);
TB = layers.B_Cu.tracks; TB.layer = repmat({'B_Cu'}, height(TB), 1);
T = [TF; TB];
T.len = hypot(T.x2 - T.x1, T.y2 - T.y1);
netNames = setdiff(unique([pads.net; T.net; vias.net]), {'', 'N/C'});
n = numel(netNames);
nPads = zeros(n, 1); lenF = zeros(n, 1); lenB = zeros(n, 1); nV = zeros(n, 1); widths = cell(n, 1);
for k = 1:n
    nm = netNames{k};
    nPads(k) = sum(strcmp(pads.net, nm));
    sel = strcmp(T.net, nm);
    lenF(k) = sum(T.len(sel & strcmp(T.layer, 'F_Cu')));
    lenB(k) = sum(T.len(sel & strcmp(T.layer, 'B_Cu')));
    widths{k} = unique(round(T.width(sel), 3))';
    nV(k) = sum(strcmp(vias.net, nm));
end
nets = table(netNames, nPads, lenF, lenB, lenF + lenB, widths, nV, ...
    'VariableNames', {'net', 'nPads', 'lenF', 'lenB', 'len', 'widths', 'nVias'});
nets = sortrows(nets, 'len', 'descend');

% ---- parallel runs between different signal nets (FR-2.7) ----
coupling = parallelRuns(T, {'GND'}, 1.0);

% ---- stackup ----
st = struct('thickness', J.GeneralSpecs.BoardThickness, 'layers', J.GeneralSpecs.LayerNumber);
if isfield(J, 'MaterialStackup'), st.material = J.MaterialStackup; end
if isfield(J, 'DesignRules'), st.rules = J.DesignRules; end

board.source = struct('folder', gerberDir, 'files', {files}, 'read', datetime('now'));
board.stackup = st;
board.outline = outline; board.size = sz;
board.layers = layers;
board.pads = pads; board.components = components; board.nets = nets;
board.vias = vias; board.holes = holes; board.tracks = T; board.coupling = coupling;

if nargin >= 2 && ~isempty(outFile)
    save(outFile, 'board');
end
end

% ------------------------------------------------------------------------
function P = padTable(L, side, layerName) %#ok<INUSD>
F = L.flashes(~cellfun(@isempty, L.flashes.ref), :);
n = height(F);
shape = cell(n, 1); sx = zeros(n, 1); sy = zeros(n, 1);
codes = [L.apertures.code];
for k = 1:n
    a = L.apertures(codes == F.code(k));
    shape{k} = a.type;
    switch a.type
        case 'C', sx(k) = a.params(1); sy(k) = sx(k);
        case {'R', 'O'}, sx(k) = a.params(1); sy(k) = a.params(2);
        case 'RoundRect'
            r = a.params(1); c = reshape(a.params(2:9), 2, 4)';
            sx(k) = max(c(:,1)) - min(c(:,1)) + 2*r; sy(k) = max(c(:,2)) - min(c(:,2)) + 2*r;
        otherwise, sx(k) = NaN; sy(k) = NaN;
    end
end
pinNum = str2double(F.pin);
P = table(F.ref, F.pin, pinNum, F.pinName, F.net, F.x, F.y, repmat({side}, n, 1), shape, sx, sy, ...
    'VariableNames', {'ref', 'pin', 'pinNum', 'pinName', 'net', 'x', 'y', 'side', 'shape', 'sx', 'sy'});
end

function poly = chainSegments(S)
% Join line segments end to end into one closed polygon (tolerance 1 um).
tol = 1e-3;
used = false(size(S, 1), 1);
poly = S(1, 1:2); cur = S(1, 3:4); used(1) = true; poly(end+1, :) = cur;
while ~all(used)
    d1 = hypot(S(:,1) - cur(1), S(:,2) - cur(2)); d1(used) = inf;
    d2 = hypot(S(:,3) - cur(1), S(:,4) - cur(2)); d2(used) = inf;
    [m1, i1] = min(d1); [m2, i2] = min(d2);
    if min(m1, m2) > tol, break; end
    if m1 <= m2, cur = S(i1, 3:4); used(i1) = true; else, cur = S(i2, 1:2); used(i2) = true; end
    poly(end+1, :) = cur; %#ok<AGROW>
end
end

function C = parallelRuns(T, exclude, maxGap)
keep = ~ismember(T.net, [exclude, {''}]) & T.len > 0.05;
T = T(keep, :);
C = table('Size', [0 5], 'VariableTypes', {'cell', 'cell', 'cell', 'double', 'double'}, ...
    'VariableNames', {'netA', 'netB', 'layer', 'coupledLen', 'minGap'});
acc = containers.Map();
for L = {'F_Cu', 'B_Cu'}
    S = T(strcmp(T.layer, L{1}), :);
    n = height(S);
    if n < 2, continue; end
    d = [S.x2 - S.x1, S.y2 - S.y1] ./ S.len;
    for i = 1:n-1
        j = (i+1:n)';
        j = j(~strcmp(S.net(j), S.net{i}));
        if isempty(j), continue; end
        par = abs(d(j,1)*d(i,1) + d(j,2)*d(i,2)) > cosd(5);
        j = j(par);
        if isempty(j), continue; end
        % project segment j end points onto line i
        ux = d(i,1); uy = d(i,2);
        ax = S.x1(i); ay = S.y1(i);
        t1 = (S.x1(j) - ax)*ux + (S.y1(j) - ay)*uy;
        t2 = (S.x2(j) - ax)*ux + (S.y2(j) - ay)*uy;
        lo = max(0, min(t1, t2)); hi = min(S.len(i), max(t1, t2));
        ov = hi - lo;
        perp = abs(-(S.x1(j) - ax)*uy + (S.y1(j) - ay)*ux);
        gap = perp - (S.width(i) + S.width(j))/2;
        ok = ov > 0.1 & gap <= maxGap & gap > -1e-6;
        for q = find(ok)'
            a = S.net{i}; b = S.net{j(q)};
            if string(a) > string(b), [a, b] = deal(b, a); end
            kk = [a '|' b '|' L{1}];
            if isKey(acc, kk)
                v = acc(kk); acc(kk) = [v(1) + ov(q), min(v(2), gap(q))];
            else
                acc(kk) = [ov(q), gap(q)];
            end
        end
    end
end
ks = keys(acc);
for k = 1:numel(ks)
    p = strsplit(ks{k}, '|'); v = acc(ks{k});
    C(end+1, :) = {p{1}, p{2}, p{3}, v(1), v(2)}; %#ok<AGROW>
end
C = sortrows(C, 'coupledLen', 'descend');
end
