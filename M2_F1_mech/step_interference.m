function R = step_interference(board, q, plugTop)
%STEP_INTERFERENCE  Gaps between the real board (Gerber parts, M2 heights) and every
%  solid of the confirmed cyberdeck STEP, and a check of the STEP's own board dummy.
%   R.near   STEP solids within 40 mm of the board envelope, nearest first
%   R.dummy  STEP dummy parts vs the real footprints from the Gerber
if nargin < 3, plugTop = q.plug.top(end); end
A = board_assembly(board, q, plugTop);  P = A.parts;  O = A.boardOrigin;
% board envelope: PCB plate, part bodies, stand-offs
env = [O(1) O(2) O(3) O(1)+board.size(1) O(2)+board.size(2) O(3)+q.place.pcbThick];
env = [env; P.X0 P.Y0 repmat(A.zTopPcb, height(P), 1) P.X1 P.Y1 P.Ztop];
nm  = [{'PCB'}; P.ref];
G = deck_geometry(board, q);
for k = 1:size(G.holes, 1)
    env(end+1, :) = [G.holes(k,:) - 2.75, 0, G.holes(k,:) + 2.75, O(3)]; %#ok<AGROW>
    nm{end+1} = sprintf('standoff %d', k); %#ok<AGROW>
end
S = q.step.solids;
skip = startsWith(S.product, '2026-11-09-21-45') | ...      % the STEP's own board dummy
       startsWith(S.product, '2026-11-09-23-18') | ...      % cable / connector routing sketch
       contains(S.product, '케이스내부') | contains(S.product, '베이스판') | contains(S.product, 'EPDM');
S = S(~skip, :);
gap = zeros(height(S), 1);  who = cell(height(S), 1);
for i = 1:height(S)
    b = [S.X0(i) S.Y0(i) S.Z0(i) S.X1(i) S.Y1(i) S.Z1(i)];
    d = vecnorm(max(0, max(b(1:3) - env(:,4:6), env(:,1:3) - b(4:6))), 2, 2);
    [gap(i), j] = min(d);  who{i} = nm{j};
end
T = table(S.product, S.solid, gap, who, 'VariableNames', {'product','solid','gap_mm','nearestBoardItem'});
T = sortrows(T, 'gap_mm');
R.near = T(T.gap_mm < 40, :);
R.minGap = T.gap_mm(1);
% the LiDAR box ear and body separately (the STEP solid includes the ears)
eb = [G.boxEar(1:3), G.boxEar(1:3) + G.boxEar(4:6)];
bb = [G.box(1:3), G.box(1:3) + G.box(4:6)];
dE = vecnorm(max(0, max(eb(1:3) - env(:,4:6), env(:,1:3) - eb(4:6))), 2, 2);
dB = vecnorm(max(0, max(bb(1:3) - env(:,4:6), env(:,1:3) - bb(4:6))), 2, 2);
[R.earGap, je] = min(dE);  [R.bodyGap, jb] = min(dB);  R.earNearest = nm{je};  R.bodyNearest = nm{jb};
% STEP dummy vs the real board (board frame, mm)
D = q.step.solids(startsWith(q.step.solids.product, '2026-11-09-21-45') & ~startsWith(q.step.solids.solid, 'cable'), :);
map = {'CAM1','J1'; 'CAM2','J2'; 'CAM3','J3'; 'CAM4','J4'; 'J5','J5'; 'ESP32','U3'; 'MAX3232','U2'};
rows = cell(0, 9);
C = board.components;
for k = 1:size(map, 1)
    d = D(contains(D.solid, map{k,1}), :);  c = C(strcmp(C.ref, map{k,2}), :);
    if isempty(d) || isempty(c), continue; end
    dc = [(d.X0 + d.X1)/2 - O(1), (d.Y0 + d.Y1)/2 - O(2)];
    rc = [(c.xmin + c.xmax)/2, (c.ymin + c.ymax)/2];
    lab = regexp(d.solid{1}, '^[^_]*_[^_]*', 'match', 'once');
    rows(end+1, :) = {map{k,2}, lab, dc(1), dc(2), rc(1), rc(2), norm(dc - rc), ...
        sprintf('%.0fx%.0f', d.X1-d.X0, d.Y1-d.Y0), sprintf('%.0fx%.0f', c.xmax-c.xmin, c.ymax-c.ymin)}; %#ok<AGROW>
end
R.dummy = cell2table(rows, 'VariableNames', {'ref','stepSolid','step_x','step_y','real_x','real_y','offset_mm','stepSize','realPadSpan'});
end
