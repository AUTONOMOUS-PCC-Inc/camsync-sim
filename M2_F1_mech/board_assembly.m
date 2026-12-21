function A = board_assembly(board, q, plugTop)
%BOARD_ASSEMBLY  Component bodies on the board, in board and deck frames, and mass properties.
%   A = board_assembly(board, q)            J1-J4 without plugs
%   A = board_assembly(board, q, plugTop)   J1-J4 body height replaced by plugTop [mm above PCB]
%   A.parts  table: ref type x0 y0 x1 y1 (board frame) h mass  X0 Y0 X1 Y1 Ztop (deck frame)
%   A.mass [kg], A.com [m, deck frame], A.inertia [kg m^2 about COM, deck axes]
%   A.boardOrigin  deck-frame position of the board corner (bottom face) [mm]
if nargin < 3, plugTop = []; end
C = board.components;
n = height(C);
type = cell(n, 1); h = zeros(n, 1); mass = zeros(n, 1); x0 = h; x1 = h; y0 = h; y1 = h;
for k = 1:n
    type{k} = q.typeOf(C.ref{k});
    r = q.parts(strcmp(q.parts.type, type{k}), :);
    h(k) = r.h; mass(k) = r.mass;
    x0(k) = C.xmin(k) - r.growX; x1(k) = C.xmax(k) + r.growX;
    y0(k) = C.ymin(k) - r.growY; y1(k) = C.ymax(k) + r.growY;
    if strcmp(type{k}, 'camHeader') && ~isempty(plugTop), h(k) = plugTop; end
end
O = [q.place.boardX0, q.place.boardY0, q.place.standoff];       % board corner, bottom face
zTopPcb = O(3) + q.place.pcbThick;
P = table(C.ref, type, x0, y0, x1, y1, h, mass, ...
    O(1) + x0, O(2) + y0, O(1) + x1, O(2) + y1, zTopPcb + h, ...
    'VariableNames', {'ref', 'type', 'x0', 'y0', 'x1', 'y1', 'h', 'mass', 'X0', 'Y0', 'X1', 'Y1', 'Ztop'});

% ---- mass properties: FR-4 plate + copper + component boxes ----
w = board.size(1); d = board.size(2); t = q.place.pcbThick;
mPcb = w * d * t * 1e-3 * q.fr4Density + q.copperMass;          % g
boxes = [O(1), O(2), O(3), w, d, t, mPcb];                      % X0 Y0 Z0 dx dy dz m(g)
for k = 1:n
    boxes(end+1, :) = [P.X0(k), P.Y0(k), zTopPcb, P.X1(k) - P.X0(k), P.Y1(k) - P.Y0(k), P.h(k), P.mass(k)]; %#ok<AGROW>
end
m = boxes(:, 7) * 1e-3;                                         % kg
c = (boxes(:, 1:3) + boxes(:, 4:6) / 2) * 1e-3;                 % m
M = sum(m); com = sum(m .* c) / M;
I = zeros(3);
for k = 1:size(boxes, 1)
    s = boxes(k, 4:6) * 1e-3;
    Ic = m(k) / 12 * diag([s(2)^2 + s(3)^2, s(1)^2 + s(3)^2, s(1)^2 + s(2)^2]);
    r = c(k, :) - com;
    I = I + Ic + m(k) * (dot(r, r) * eye(3) - r' * r);
end
A.parts = P; A.boxes = boxes; A.mass = M; A.com = com; A.inertia = I;
A.boardOrigin = O; A.pcbMass = mPcb * 1e-3; A.zTopPcb = zTopPcb;
end
