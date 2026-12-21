function O = copper_objects(board, layer)
%COPPER_OBJECTS  Every copper object of one layer as a closed polygon (board frame, mm).
%   O struct array: kind ('pad','via','track','region'), net, ref, pin, poly (Nx2), box [xmin ymin xmax ymax],
%   width (tracks), x, y (flash centre)
L = board.layers.(layer);
codes = [L.apertures.code];
O = struct('kind', {}, 'net', {}, 'ref', {}, 'pin', {}, 'poly', {}, 'box', {}, 'width', {}, 'x', {}, 'y', {});
F = L.flashes;
for k = 1:height(F)
    a = L.apertures(codes == F.code(k));
    P = aperturePoly(a) + [F.x(k) F.y(k)];
    kind = 'pad'; if strcmp(F.func{k}, 'ViaPad'), kind = 'via'; end
    O(end+1) = mk(kind, F.net{k}, F.ref{k}, F.pin{k}, P, NaN, F.x(k), F.y(k)); %#ok<AGROW>
end
T = L.tracks;
for k = 1:height(T)
    P = capsule([T.x1(k) T.y1(k)], [T.x2(k) T.y2(k)], T.width(k) / 2);
    O(end+1) = mk('track', T.net{k}, '', '', P, T.width(k), NaN, NaN); %#ok<AGROW>
end
for k = 1:numel(L.regions)
    P = L.regions(k).poly;
    if any(P(1, :) ~= P(end, :)), P(end+1, :) = P(1, :); end
    O(end+1) = mk('region', L.regions(k).net, '', '', P, NaN, NaN, NaN); %#ok<AGROW>
end
end

function o = mk(kind, net, ref, pin, P, w, x, y)
o = struct('kind', kind, 'net', net, 'ref', ref, 'pin', pin, 'poly', P, ...
    'box', [min(P) max(P)], 'width', w, 'x', x, 'y', y);
end

function P = aperturePoly(a)
n = 48;
switch a.type
    case 'C'
        t = linspace(0, 2*pi, n + 1)'; P = a.params(1) / 2 * [cos(t) sin(t)];
    case 'R'
        w = a.params(1) / 2; h = a.params(2) / 2; P = [-w -h; w -h; w h; -w h; -w -h];
    case 'O'
        w = a.params(1); h = a.params(2); r = min(w, h) / 2;
        if w >= h, P = capsule([-(w/2 - r) 0], [w/2 - r 0], r); else, P = capsule([0 -(h/2 - r)], [0 h/2 - r], r); end
    case 'RoundRect'
        r = a.params(1); c = reshape(a.params(2:9), 2, 4)'; c(:, 2) = -c(:, 2);   % gerber y up -> board y down
        lo = min(c); hi = max(c);
        P = roundRect(lo, hi, r);
    otherwise
        error('copper_objects:aperture', 'aperture type %s not handled', a.type);
end
end

function P = capsule(p1, p2, r)
d = p2 - p1; L = norm(d);
if L < 1e-9, t = linspace(0, 2*pi, 33)'; P = p1 + r * [cos(t) sin(t)]; return; end
u = d / L; nrm = [-u(2) u(1)]; a0 = atan2(nrm(2), nrm(1));
t1 = linspace(a0, a0 + pi, 17)'; t2 = linspace(a0 + pi, a0 + 2*pi, 17)';
P = [p1 + r * [cos(t1) sin(t1)]; p2 + r * [cos(t2) sin(t2)]];
P(end+1, :) = P(1, :);
end

function P = roundRect(lo, hi, r)
cs = [hi(1) hi(2); lo(1) hi(2); lo(1) lo(2); hi(1) lo(2)];   % corner centres
st = [0 pi/2 pi 3*pi/2];
P = zeros(0, 2);
for k = 1:4
    t = linspace(st(k), st(k) + pi/2, 9)';
    P = [P; cs(k, :) + r * [cos(t) sin(t)]]; %#ok<AGROW>
end
P(end+1, :) = P(1, :);
end
