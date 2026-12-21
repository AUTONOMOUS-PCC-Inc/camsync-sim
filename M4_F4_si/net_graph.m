function G = net_graph(board, net)
%NET_GRAPH  Conductor graph of one net from the Gerber tracks (both layers, vias and THT pads join layers).
%   G.xy      node coordinates (mm), G.E  edges [i j len width] (+ G.layer), G.pad  table ref pin node
T = board.tracks(strcmp(board.tracks.net, net), :);
P = [T.x1 T.y1; T.x2 T.y2];
key = round(P * 1000);
[uk, ~, ic] = unique(key, 'rows', 'stable');
xy = uk / 1000;
n = height(T);
E = [ic(1:n) ic(n+1:end) T.len T.width]; lay = T.layer;
% split edges at nodes lying on their interior (T junctions)
changed = true;
while changed
    changed = false;
    for e = 1:size(E, 1)
        a = xy(E(e,1), :); b = xy(E(e,2), :); ab = b - a; L2 = dot(ab, ab);
        if L2 == 0, continue; end
        t = ((xy(:,1) - a(1)) * ab(1) + (xy(:,2) - a(2)) * ab(2)) / L2;
        dd = hypot(xy(:,1) - (a(1) + t*ab(1)), xy(:,2) - (a(2) + t*ab(2)));
        k = find(t > 1e-6 & t < 1 - 1e-6 & dd < 1e-3, 1);
        if ~isempty(k)
            w = E(e, 4); j = E(e, 2);
            E(e, :) = [E(e,1) k norm(xy(k,:) - a) w];
            E(end+1, :) = [k j norm(b - xy(k,:)) w]; %#ok<AGROW>
            lay(end+1) = lay(e); %#ok<AGROW>
            changed = true; break
        end
    end
end
% KiCad sometimes writes the same short segment twice: keep one copy
k = sort(E(:, 1:2), 2);
[~, iu] = unique([k round(E(:, 3), 4)], 'rows', 'stable');
E = E(iu, :); lay = lay(iu);
keep = E(:,1) ~= E(:,2); E = E(keep, :); lay = lay(keep);
% pads of this net -> nearest node inside the pad
Pd = board.pads(strcmp(board.pads.net, net), :);
node = zeros(height(Pd), 1);
for k = 1:height(Pd)
    d = hypot(xy(:,1) - Pd.x(k), xy(:,2) - Pd.y(k));
    [m, i] = min(d);
    if m <= max(Pd.sx(k), Pd.sy(k)) / 2 + 0.01
        node(k) = i;
    else                                   % pad without a track endpoint (should not happen)
        xy(end+1, :) = [Pd.x(k) Pd.y(k)]; node(k) = size(xy, 1); %#ok<AGROW>
    end
end
G.net = net; G.xy = xy; G.E = E; G.layer = lay;
G.pad = table(Pd.ref, Pd.pin, node, 'VariableNames', {'ref', 'pin', 'node'});
end
