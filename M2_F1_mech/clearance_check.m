function R = clearance_check(board, q)
%CLEARANCE_CHECK  FR-1.9 / FR-1.10 height and plan clearance of the board in the cyberdeck.
%   R.table   one row per plug scenario: top of J1-J4, highest part, clearance under the
%             LiDAR box for parts below it, horizontal distance from J1-J4 to the box,
%             clearance to the top plate
%   R.under   parts whose plan overlaps the LiDAR box (any scenario) with their clearance
%   R.reported check of the reply's numbers (47.6 vs 70)
G = deck_geometry(board, q);
bx = G.box;                        % [X0 Y0 Z0 dX dY dZ]
rows = cell(0, 8); under = table();
for s = 1:numel(q.plug.scen)
    A = board_assembly(board, q, q.plug.top(s));
    P = A.parts;
    ov = P.X1 > bx(1) & P.X0 < bx(1) + bx(4) & P.Y1 > bx(2) & P.Y0 < bx(2) + bx(5);
    clr = bx(3) - P.Ztop;                                % vertical gap below the box
    cam = startsWith(P.ref, 'J') & ~strcmp(P.ref, 'J5');
    % horizontal (plan) distance from each camera connector body to the box footprint
    dx = max(0, max(bx(1) - P.X1(cam), P.X0(cam) - (bx(1) + bx(4))));
    dy = max(0, max(bx(2) - P.Y1(cam), P.Y0(cam) - (bx(2) + bx(5))));
    dCam = min(hypot(dx, dy));
    [zMax, iMax] = max(P.Ztop);
    minUnder = min([clr(ov); inf]);
    rows(end+1, :) = {q.plug.scen{s}, max(P.Ztop(cam)), zMax, P.ref{iMax}, minUnder, ...
                      strjoin(P.ref(ov)', ' '), dCam, q.deck.topZ - zMax}; %#ok<AGROW>
    if s == numel(q.plug.scen)
        under = P(ov, {'ref', 'type', 'h', 'Ztop'}); under.clearance = clr(ov);
    end
end
R.table = cell2table(rows, 'VariableNames', {'scenario', 'camTopZ', 'maxTopZ', 'maxPart', ...
    'minClearUnderBox', 'partsUnderBox', 'camToBoxPlan', 'clearToTopPlate'});
R.under = under;
R.reported = struct('topZ', q.reportedTop, 'boxBottom', q.box.bottomZ, 'gap', q.box.bottomZ - q.reportedTop);
R.geometry = G;
% sensitivity: how close may the board come to the wall before a part goes under the box
gaps = 0:2:40; worst = zeros(size(gaps));
for k = 1:numel(gaps)
    qq = q; qq.place.gapToWall = gaps(k);
    Gk = deck_geometry(board, qq); A = board_assembly(board, qq, q.plug.top(end)); P = A.parts;
    b = Gk.box;
    ov = P.X1 > b(1) & P.X0 < b(1) + b(4) & P.Y1 > b(2) & P.Y0 < b(2) + b(5);
    worst(k) = min([b(3) - P.Ztop(ov); inf]);
end
R.gapSweep = table(gaps', worst', 'VariableNames', {'gapToWall', 'minClearUnderBox'});
end
