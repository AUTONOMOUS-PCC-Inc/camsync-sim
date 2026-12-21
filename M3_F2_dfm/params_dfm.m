function d = params_dfm()
%PARAMS_DFM  Fabrication limits and connector candidates for M3 (FR-2.6, PRD v0.4).
%   [doc] = fab_spec.txt / camsync-job.gbrjob / reply 2026-11-10, [est] = shop default, [ds] = datasheet
d.minTrackSignal = 0.25;      % mm [doc] fab_spec
d.minTrackPower  = 0.50;      % mm [doc] fab_spec (+5V, +3V3)
d.powerNets      = {'+5V', '+3V3'};
d.minGap         = 0.20;      % mm [doc] fab_spec / gbrjob PadToPad, PadToTrack, TrackToTrack
d.minGapRegion   = 0.50;      % mm [doc] gbrjob TrackToRegion / RegionToRegion (copper pour)
d.viaPad         = 0.80;      % mm [doc]
d.viaDrill       = 0.40;      % mm [doc]
d.minAnnular     = 0.20;      % mm [doc] via annular ring (fab_spec states it for vias)
d.minAnnularPad  = 0.15;      % mm [est] usual shop minimum for component pads (no spec value)
d.drillSet       = [0.40 0.75 0.80 1.00 1.30 1.60];   % mm [doc] fab_spec tool list
d.minEdgeGap     = 0.30;      % mm [est] usual shop minimum copper-to-board-edge (no spec value)
d.minHoleWeb     = 0.25;      % mm [est] usual minimum drill-to-drill web
d.screwHeadDia   = 6.0;       % mm [doc] reply sec. 5 (M3 head Ø6)
d.cam.refs       = {'J1', 'J2', 'J3', 'J4'};
d.cam.pitch      = 3.50;      % mm [doc]
d.cam.drill      = 1.30;      % mm [doc]
d.cam.pad        = 2.40;      % mm [doc]
d.cam.annular    = 0.55;      % mm [doc]
d.tol            = 0.005;     % mm geometric tolerance (arc polygonisation)

% Connector candidates for J1-J4. NaN = value still to be read from the datasheet / a real part.
%  name, pitch, pinA, pinB (cross-section), pinShape, recHole, bodyLen, bodyDepth, source
d.candidates = {
 'Phoenix MCV 1,5/8-G-3,5 (1843664)', 3.5, 0.8, 0.8, 'square', 1.2, 29.4, 7.25, '[ds] MCV 1,5/..-G-3,5 series: pin 0.8 x 0.8, hole 1.2, l 7.25; 8-pos w = 15.4 (4-pos) + 4 x 3.5'
 'same part, as written in fab_spec',  3.5, 1.0, 1.0, 'square', 1.3, NaN, NaN, '[doc] fab_spec: 1.0 x 1.0 pin, 1.30 recommended'
 'KF2EDGV-3.5-8P (Kefa)',             3.5, NaN, NaN, 'square', NaN, NaN, NaN, 'datasheet values needed'
 '15EDGVC-3.5-08P',                   3.5, NaN, NaN, 'square', NaN, NaN, NaN, 'datasheet values needed'
 };
d.minPinClear = 0.10;         % mm [est] hole minus pin diagonal, minimum for hand insertion/solder fill
end
