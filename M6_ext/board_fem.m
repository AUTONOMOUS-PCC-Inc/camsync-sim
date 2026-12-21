function R = board_fem(board, x, massTotal, Hmax)
%BOARD_FEM  FR-1.8 finite-element model of the PCB (PDE Toolbox).
%  FR-4 plate with the four M3 mounting holes, clamped at the standoffs
%  (hole wall and a 6 mm diameter footprint on the bottom face).
%  Component mass is smeared over the plate (effective density).
%  Returns natural frequencies and the static response to x.fem.nG g.
if nargin < 4, Hmax = 4e-3; end
mm = 1e-3;  t = x.fem.t;
o = board.outline;  lo = min(o)*mm;  hi = max(o)*mm;
H = board.holes(~board.holes.plated & board.holes.dia > 3, :);
gd = [3 4 lo(1) hi(1) hi(1) lo(1) lo(2) lo(2) hi(2) hi(2)]';
ns = 'B';  sf = 'B';
for k = 1:height(H)
    % standoff footprint ring as a separate face so it can be clamped
    gd(:, end+1) = [1 H.x(k)*mm H.y(k)*mm x.fem.standoffR zeros(1,6)]'; %#ok<AGROW>
    gd(:, end+1) = [1 H.x(k)*mm H.y(k)*mm H.dia(k)/2*mm zeros(1,6)]'; %#ok<AGROW>
    ns = char(ns, sprintf('S%d', k), sprintf('H%d', k));
    sf = [sf sprintf('+S%d-H%d', k, k)]; %#ok<AGROW>
end
sf = ['(' sf ')'];
for k = 1:height(H), sf = [sf sprintf('-H%d', k)]; end %#ok<AGROW>
g = decsg(gd, sf, ns');
gm = extrude(fegeometry(g), t);
area = prod(hi - lo) - height(H)*pi*(H.dia(1)/2*mm)^2;
rhoEff = massTotal / (area*t);
mdl = femodel(AnalysisType = "structuralModal", Geometry = gm);
mdl.MaterialProperties = materialProperties(YoungsModulus = x.fem.E, PoissonsRatio = x.fem.nu, MassDensity = rhoEff);
% clamped faces: bottom annulus under each standoff + hole wall
fix = [];
for k = 1:height(H)
    c = [H.x(k) H.y(k)]*mm;  r1 = H.dia(k)/2*mm;  r2 = x.fem.standoffR;
    fix = [fix, nearestFace(gm, [c + [(r1+r2)/2 0], 0])]; %#ok<AGROW>
    fix = [fix, nearestFace(gm, [c + [r1 0], t/2])]; %#ok<AGROW>
end
fix = unique(fix);
mdl.FaceBC(fix) = faceBC(Constraint = "fixed");
mdl = generateMesh(mdl, Hmax = Hmax);
rm = solve(mdl, FrequencyRange = [-1 6000]*2*pi);
R.fn = rm.NaturalFrequencies/(2*pi);
R.modal = rm;
% static: nG gravity normal to the board (worst case for bending)
mdl.AnalysisType = "structuralStatic";
mdl.CellLoad = cellLoad(Gravity = [0 0 -x.fem.nG*x.fem.g]);
rs = solve(mdl);
R.uzMax = max(abs(rs.Displacement.uz));
R.vmMax = max(rs.VonMisesStress);
R.static = rs;  R.rhoEff = rhoEff;  R.massTotal = massTotal;
R.nNodes = size(mdl.Geometry.Mesh.Nodes, 2);  R.fixedFaces = fix;  R.mdl = mdl;
% hand check: simply supported square plate on 4 corner points is not closed-form;
% give the clamped-free plate bending scale instead: D = E t^3 / 12 (1 - nu^2)
R.D = x.fem.E*t^3/(12*(1 - x.fem.nu^2));
end
