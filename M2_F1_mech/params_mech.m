function q = params_mech()
%PARAMS_MECH  Inputs for M2 (F1 mechanics). Every value carries its source:
%   [doc]  = written in a project document (file named next to it)
%   [est]  = engineering estimate, replace when measured
% Frames
%   board frame : x right, y down, origin at board corner (KiCad / Gerber), mm
%   deck frame  : X along the 555 mm base plate from the PCB end toward the partition (STEP x - 2.5),
%                 Y across the plate (STEP y - 2.5), Z up from the base-plate top (STEP z - 9), mm

%% Cyberdeck geometry: confirmed 3D model (주식회사 에임, 01_사이버덱_전체조립.step, 2026-12-14)
%  Per-solid boxes are in data/deck_step_solids.csv (deck frame), made by tools/step_bbox.py.
%  [STEP] = read from that file. The older manual-based estimates are kept in q.old for comparison.
q.step.file = fullfile(fileparts(mfilename('fullpath')), 'data', 'deck_step_solids.csv');
S = readtable(q.step.file, 'TextType', 'char', 'Delimiter', ',', 'Encoding', 'UTF-8');
q.step.solids = S;
pick = @(pat) S(contains(S.solid, pat) | contains(S.product, pat), :);
q.old = struct('boardX0', 10, 'boardY0', (238 - 139.1)/2, 'gapToWall', 5, 'boxSize', [32 84 84], ...
    'boxBottomZ', 70, 'boxCenterY', 119, 'pillarXY', [12 12; 277.5 12; 543 12; 12 226; 277.5 226; 543 226]);
q.deck.base      = [555 238 3];       % [STEP] 02 base plate AL 3T 555 x 238
pl = pick('pillar');                  % 03 pillars D16 L200
q.deck.pillarDia = 16;                % [STEP]
q.deck.pillarLen = 200;               % [STEP]
q.deck.pillarXY  = sortrows([(pl.X0 + pl.X1)/2, (pl.Y0 + pl.Y1)/2], [2 1]);   % [STEP]
q.deck.topZ      = 200;               % [STEP] 04 top plate underside
pt = pick('격벽');
q.deck.partition = [pt.Y1 - pt.Y0, pt.Z1 - pt.Z0, pt.X1 - pt.X0];   % [STEP] 180 (Y) x 199.5 (Z) x 3
q.deck.partitionX0 = pt.X0;           % [STEP] signal-side face of the partition
q.deck.partitionY0 = pt.Y0;
q.deck.caseInner = [560 243 240];     % [STEP] 00 case inner frame

%% Board placement in the deck  [STEP] PCB and M3 stand-offs H12 (125 x 125 pattern)
pc = pick('PCB');
q.place.standoff   = pc.Z0;           % [STEP] 12 mm brass stand-off
q.place.boardX0    = pc.X0;           % [STEP] board corner (camera-connector edge)
q.place.boardY0    = pc.Y0;           % [STEP]
q.place.gapToWall  = q.deck.partitionX0 - (pc.X1);   % [STEP] board edge (J5 side) to partition face
q.place.pcbThick   = pc.Z1 - pc.Z0;   % [STEP] 1.6

%% LiDAR interface box (Polycase LP-41F, flanged) on the partition  [STEP]
%  The STEP solid's box (57.1-165.1) includes the mounting ears. Point analysis of the solid:
%  ears 3.2 mm thick against the wall, Y 90.1-122.9, Z 57.1-69.3 and 153.0-165.1;
%  enclosure body Z 69.3-153.0 (83.7), X 148.3-178.5 (30.2), Y 64.65-148.35 (83.7).
bx = pick('LP-41F');
q.box.size      = [bx.X1 - bx.X0, bx.Y1 - bx.Y0, 83.7];   % [STEP] depth from wall, width Y, body height Z
q.box.bottomZ   = 69.3;               % [STEP] body underside (reply 2026-11-10 said 70)
q.box.centerY   = (bx.Y0 + bx.Y1)/2;  % [STEP] not centred on the plate
q.box.ear       = [bx.X1 - 3.2, 90.1, bx.Z0, 3.2, 32.8, 69.3 - bx.Z0];   % [STEP] lower ear [X0 Y0 Z0 dX dY dZ]
q.box.boltPitch = 95.25;              % [doc] M4 x 2 on the partition

%% Component bodies: height above PCB top [mm], mass [g], plan growth beyond pads [mm]
%  type          height  mass  growX growY  source
T = {
 'camHeader'     13.0    4.0   3.5   2.0   'est: Phoenix MCV 1,5/8-G-3,5 body'
 'screwTerm'     14.0    5.0   2.5   3.0   'est: 5.08 mm 3-pin screw terminal'
 'devkit'        13.4   13.0   1.5   1.5   'est: 8.5 header + 1.6 PCB + 3.3 USB-C; 10 g kit + 2 headers'
 'dipSocket'      8.0    1.5   1.0   1.5   'est: DIP socket 4.2 + IC'
 'elcap'         12.0    1.0   0.0   0.0   'est: 6.3 x 11 mm (BOM: dia 6.3)'
 'disc'           8.0    0.3   0.5   1.0   'est: 5 mm-pitch ceramic disc'
 'to92'           8.0    0.2   0.5   0.5   'est: TO-92'
 'axial'          3.0    0.25  0.5   0.5   'est: 1/4 W axial lying flat'
 };
q.parts = cell2table(T, 'VariableNames', {'type', 'h', 'mass', 'growX', 'growY', 'source'});
q.typeOf = @partType;

%% Camera plug scenarios for J1-J4 (reply 2026-11-10 sec. 6: plug adds 20-25 mm above the board)
q.plug.scen  = {'header only', 'plug 20 mm', 'plug 25 mm', 'plug 25 + wire bend'};
q.plug.top   = [13 20 25 25 + 20];    % [doc]/[est] height above PCB top; wire bend 20 mm is [est]
q.reportedTop = 47.6;                 % [doc] reply sec. 6 "board parts highest point 47.6"

%% Board material
q.fr4Density = 1.85;                  % g/cm^3 [est]
q.copperMass = 7;                     % g [est] back-side GND pour + front copper (35 um)

%% Stand-off joint stiffness for the vibration model (FR-1.3)
q.mount.kAxial  = 1.0e7;              % N/m per stand-off [est] clamped M3 joint (brass hex alone ~1e8)
q.mount.kLat    = 2.0e6;              % N/m per stand-off [est] (brass hex 12 mm alone ~2e7)
q.mount.kRot    = 5;                  % N*m/rad per stand-off [est]
q.mount.zeta    = 0.05;               % damping ratio [est]
q.vib.levels_g  = 1;                  % reference level 1 g (sensor-frame spec "1 G"), see SEM 2026-07-27
q.vib.freqs     = [10 30 100 300 1000];   % Hz, sine dwell
end

function t = partType(ref)
if any(strcmp(ref, {'J1', 'J2', 'J3', 'J4'})), t = 'camHeader';
elseif strcmp(ref, 'J5'), t = 'screwTerm';
elseif strcmp(ref, 'U3'), t = 'devkit';
elseif any(strcmp(ref, {'U1', 'U2'})), t = 'dipSocket';
elseif strcmp(ref, 'C1'), t = 'elcap';
elseif startsWith(ref, 'C'), t = 'disc';
elseif startsWith(ref, 'Q'), t = 'to92';
elseif startsWith(ref, 'R'), t = 'axial';
else, t = 'axial';
end
end
