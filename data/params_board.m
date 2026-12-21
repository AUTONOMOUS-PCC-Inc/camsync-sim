function p = params_board()
%PARAMS_BOARD  Paths and fixed reference values for camsync rev B.
%   Edit gerberDir to point at another board revision; everything else
%   (run_all, tests) reads from here.
root = fileparts(fileparts(mfilename('fullpath')));
p.root      = root;
p.gerberDir = fullfile(fileparts(root), 'camsync_revB_gerber_2026-11-10');   % read-only source
p.boardMat  = fullfile(root, 'data', 'board.mat');
% Simulink cache (.slxc, slprj) -> cache/, whichever script or test is run first
p.cacheDir = fullfile(root, 'cache');
try
    if ~strcmp(Simulink.fileGenControl('get', 'CacheFolder'), p.cacheDir)
        Simulink.fileGenControl('set', 'CacheFolder', p.cacheDir, 'CodeGenFolder', p.cacheDir, 'createDir', true);
    end
catch   % Simulink not installed: nothing to do
end
p.refNetlist = fullfile(root, 'data', 'ref', 'camsync_sch.net');          % KiCad netlist of the reconstructed schematic
% milestone folders (PRD v0.4, section 8)
p.dir.M1 = fullfile(root, 'M1_F2_gerber');   % Gerber parser, board model, netlist check
p.dir.M2 = fullfile(root, 'M2_F1_mech');     % cyberdeck + board mechanics, height clearance
p.dir.M3 = fullfile(root, 'M3_F2_dfm');      % fab-spec dimension checks
p.dir.M4 = fullfile(root, 'M4_F4_si');       % impedance, IR drop, FSYNC ringing
p.dir.M5 = fullfile(root, 'M5_F3_timing');   % PPS/FSYNC/NMEA timing, skew Monte Carlo
p.dir.M6 = fullfile(root, 'M6_ext');         % toolbox-dependent extensions
p.reports = fullfile(p.dir.M1, 'reports');   % kept for older scripts (M1 reports)

% Values the board must reproduce (sources: Gerber, fab_spec, BOM 2026-11-16).
p.expect.nComponents = 39;
p.expect.nPads       = 175;
p.expect.nNets       = 34;
p.expect.nPTH        = 205;
p.expect.nPTHTools   = 6;
p.expect.nNPTH       = 4;
p.expect.size        = [139.1 139.1];     % mm
p.expect.mountHoles  = [7.05 7.05; 7.05 132.05; 132.05 7.05; 132.05 132.05];  % mm, y down
p.expect.mountDia    = 3.2;

% fab_spec / gbrjob design limits (FR-2.6)
p.rules.minTrack   = 0.25;   % mm signal
p.rules.minPower   = 0.50;   % mm power
p.rules.minGap     = 0.20;   % mm
p.rules.viaPad     = 0.80;   % mm
p.rules.viaDrill   = 0.40;   % mm
p.rules.camPitch   = 3.50;   % mm, J1-J4
p.rules.camDrill   = 1.30;   % mm
p.rules.camPad     = 2.40;   % mm
end
