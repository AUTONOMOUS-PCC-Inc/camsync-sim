function R = em_net(board, x, net, src, loads, f, maxEdge)
%EM_NET  FR-4.6 MoM model of one single-layer net from the Gerber tracks.
%  Copper = union of the net's front-layer tracks and its pads; ground =
%  ideal plane under the net's bounding box (+ 5 mm). Ports (50 ohm) at the
%  source pin and at each load pad. Returns S-parameters and the group delay
%  from the source to every load, next to the M4 estimate (path length x tpd).
if nargin < 7, maxEdge = 3e-3; end
T = board.tracks(strcmp(board.tracks.net, net), :);
assert(all(strcmp(T.layer, 'F_Cu')), 'em_net handles single-layer (F_Cu) nets only');
toM = @(xy) [xy(:,1), -xy(:,2)]*1e-3;               % board mm (y down) -> metres (y up)
shp = [];
for k = 1:height(T)
    a = toM([T.x1(k) T.y1(k)]);  b = toM([T.x2(k) T.y2(k)]);  L = norm(b - a);
    if L < 1e-6, continue; end
    s = traceRectangular('Length', L, 'Width', T.width(k)*1e-3, 'Center', [0 0]);
    s = rotateZ(s, atan2d(b(2)-a(2), b(1)-a(1)));
    s = translate(s, [(a+b)/2 0]);
    shp = addshape(shp, s);
    for e = {a, b}
        c = antenna.Circle('Radius', T.width(k)*1e-3/2, 'Center', e{1}, 'NumPoints', 12);
        shp = addshape(shp, c);
    end
end
P = board.pads(strcmp(board.pads.net, net), :);
for k = 1:height(P)
    c = antenna.Circle('Radius', min(P.sx(k), P.sy(k))*1e-3/2, 'Center', toM([P.x(k) P.y(k)]), 'NumPoints', 16);
    shp = addshape(shp, c);
end
allxy = toM([T.x1 T.y1; T.x2 T.y2; P.x P.y]);
lo = min(allxy) - 5e-3;  hi = max(allxy) + 5e-3;
gnd = traceRectangular('Length', hi(1)-lo(1), 'Width', hi(2)-lo(2), 'Center', (lo+hi)/2);
d = dielectric('Name','FR4', 'EpsilonR', x.em.er, 'LossTangent', x.em.tand, 'Thickness', x.em.h);
pin = @(ref, pn) P(strcmp(P.ref, ref) & strcmp(P.pin, pn), :);
ports = [src; loads];
FL = zeros(numel(ports)/2, 4);
for k = 1:size(ports, 1)
    q = pin(ports{k,1}, ports{k,2});
    FL(k,:) = [toM([q.x q.y]) 1 3];
end
pcb = pcbComponent('Name', net, 'BoardShape', gnd, 'BoardThickness', x.em.h, ...
    'Layers', {shp, d, gnd}, 'FeedLocations', FL, 'FeedDiameter', 0.5e-3);
mesh(pcb, 'MaxEdgeLength', maxEdge);
S = sparameters(pcb, f);
R.S = S;  R.f = f(:);  R.ports = ports;  R.pcb = pcb;
% group delay source -> load k from the unwrapped phase of S(k,1)
n = size(ports, 1);
R.gd = zeros(numel(f), n-1);
for k = 2:n
    ph = unwrap(angle(squeeze(S.Parameters(k,1,:))));
    R.gd(:,k-1) = -gradient(ph, 2*pi*R.f);
end
% M4 estimate: shortest conductor path x tpd
G = net_graph(board, net);
g = graph(G.E(:,1), G.E(:,2), G.E(:,3));
node = @(ref, pn) G.pad.node(strcmp(G.pad.ref, ref) & strcmp(G.pad.pin, pn));
s0 = node(src{1}, src{2});
R.pathLen = zeros(1, n-1);
for k = 2:n, [~, R.pathLen(k-1)] = shortestpath(g, s0, node(ports{k,1}, ports{k,2})); end
end

function s = addshape(s, t)
if isempty(s), s = t; else, s = s + t; end
end
