function fig = plot_deck3d(board, q, plugTop, file)
%PLOT_DECK3D  3D view of the signal side of the cyberdeck with the board, parts and LiDAR box.
if nargin < 3, plugTop = q.plug.top(end); end
G = deck_geometry(board, q); A = board_assembly(board, q, plugTop); P = A.parts;
fig = figure('Color', 'w', 'Position', [60 60 1100 750], 'Visible', 'off');
try, theme(fig, 'light'); catch, end
ax = axes(fig); hold(ax, 'on'); axis(ax, 'equal'); grid(ax, 'on'); view(ax, -128, 24);
xlabel(ax, 'X [mm] (toward partition)'); ylabel(ax, 'Y [mm]'); zlabel(ax, 'Z [mm] above base');
drawBox(ax, G.base, [0.75 0.75 0.78], 1);
drawBox(ax, G.partition, [0.80 0.80 0.84], 0.22);
drawBox(ax, G.box, [0.25 0.40 0.85], 0.85);
drawBox(ax, G.boxEar, [0.25 0.40 0.85], 0.85);
% other solids of the confirmed STEP on the signal side (L-blocks, tie mounts, straps ...)
S = G.step;
keep = S.X0 < G.xWall + 20 & ~startsWith(S.product, '2026-11-09-21-45') & ~startsWith(S.product, '2026-11-09-23-18') ...
     & ~contains(S.product, {'케이스내부', '베이스판', 'EPDM', '격벽', '기둥', 'LP-41F', '상판'}) & ~contains(S.solid, 'LP-41F');
S = S(keep, :);
for k = 1:height(S)
    drawBox(ax, [S.X0(k) S.Y0(k) S.Z0(k) S.X1(k)-S.X0(k) S.Y1(k)-S.Y0(k) S.Z1(k)-S.Z0(k)], [0.55 0.55 0.6], 0.35);
end
O = A.boardOrigin;
drawBox(ax, [O, board.size, q.place.pcbThick], [0.15 0.55 0.25], 1);
for k = 1:size(G.holes, 1)
    [X, Y, Z] = cylinder(3, 16);
    surf(ax, X + G.holes(k, 1), Y + G.holes(k, 2), Z * q.place.standoff, 'FaceColor', [0.8 0.65 0.2], 'EdgeColor', 'none');
end
for k = 1:size(G.pillars, 1)
    [X, Y, Z] = cylinder(G.pillars(k, 3)/2, 20);
    surf(ax, X + G.pillars(k, 1), Y + G.pillars(k, 2), Z * G.pillars(k, 4), 'FaceColor', [0.6 0.6 0.62], 'EdgeColor', 'none', 'FaceAlpha', 0.6);
end
cmap = containers.Map({'camHeader', 'screwTerm', 'devkit', 'dipSocket', 'elcap', 'disc', 'to92', 'axial'}, ...
    {[0.95 0.5 0.1], [0.2 0.6 0.3], [0.15 0.15 0.15], [0.3 0.3 0.3], [0.1 0.1 0.5], [0.8 0.6 0.2], [0.2 0.2 0.2], [0.7 0.55 0.45]});
for k = 1:height(P)
    drawBox(ax, [P.X0(k), P.Y0(k), A.zTopPcb, P.X1(k) - P.X0(k), P.Y1(k) - P.Y0(k), P.h(k)], cmap(P.type{k}), 0.95);
end
xlim(ax, [0 G.xWall + 20]); ylim(ax, [0 q.deck.base(2)]); zlim(ax, [-3 170]);
title(ax, sprintf('Cyberdeck signal side - J1-J4 top %.0f mm above PCB', plugTop));
camlight(ax); lighting(ax, 'gouraud');
if nargin >= 4 && ~isempty(file), exportgraphics(fig, file, 'Resolution', 140); end
end

function drawBox(ax, b, c, a)
x = b(1) + [0 1 1 0 0 1 1 0] * b(4); y = b(2) + [0 0 1 1 0 0 1 1] * b(5); z = b(3) + [0 0 0 0 1 1 1 1] * b(6);
F = [1 2 3 4; 5 6 7 8; 1 2 6 5; 2 3 7 6; 3 4 8 7; 4 1 5 8];
patch(ax, 'Vertices', [x' y' z'], 'Faces', F, 'FaceColor', c, 'FaceAlpha', a, 'EdgeColor', [0.2 0.2 0.2], 'LineWidth', 0.3);
end
