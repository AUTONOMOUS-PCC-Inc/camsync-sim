function G = deck_geometry(board, q)
%DECK_GEOMETRY  Boxes and cylinders of the cyberdeck around the board (deck frame, mm).
%   G.base, G.partition, G.box, G.top : [X0 Y0 Z0 dX dY dZ]
%   G.pillars : [X Y dia len]   G.holes : stand-off positions [X Y]
O = [q.place.boardX0, q.place.boardY0];
xWall = O(1) + board.size(1) + q.place.gapToWall;              % partition face (signal side)
G.base = [0 0 -q.deck.base(3), q.deck.base(1), q.deck.base(2), q.deck.base(3)];
pY0 = q.deck.partitionY0;
G.partition = [xWall, pY0, 0, q.deck.partition(3), q.deck.partition(1), q.deck.partition(2)];
G.box = [xWall - q.box.size(1), q.box.centerY - q.box.size(2)/2, q.box.bottomZ, q.box.size];
G.top = [0 0 q.deck.topZ, q.deck.base(1), q.deck.base(2), q.deck.base(3)];
G.pillars = [q.deck.pillarXY, repmat([q.deck.pillarDia q.deck.pillarLen], size(q.deck.pillarXY, 1), 1)];
H = board.holes(~board.holes.plated, :);
G.holes = [O(1) + H.x, O(2) + H.y];
G.xWall = xWall;
G.boxEar = q.box.ear;
G.step = q.step.solids;
end
