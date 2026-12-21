function L = gerber_read(file)
%GERBER_READ  Read one RS-274X (Gerber X2) layer file.
%   L = gerber_read(file) returns a struct with
%     .file, .fileFunction, .units ('mm')
%     .apertures   struct array: code, type ('C','R','O','RoundRect',...),
%                  params (numeric), func (TA.AperFunction)
%     .flashes     table: x y code ref pin pinName net func
%     .tracks      table: x1 y1 x2 y2 width net code func
%     .regions     struct array: poly (Nx2), net, func
%
%   Coordinates are returned in the board frame used by KiCad:
%   x to the right, y DOWN (y = -Ygerber), in millimetres.
%   Arcs (G02/G03, G75) are converted to short line segments.
%   Supported: %FS, %MO, %AD (C/R/O/macro), %AM (stored by name), %TA/%TO/%TD,
%   %TF, %LP (dark only), D01/D02/D03, G01/G02/G03/G36/G37/G75.

txt = fileread(file);
tok = regexp(txt, '%[^%]*%|[^%*\r\n][^*%]*\*', 'match');

L = struct('file', file, 'fileFunction', '', 'units', 'mm');
fmtDiv = 1e6;                       % default 4.6
unitScale = 1;
apert = struct('code', {}, 'type', {}, 'params', {}, 'func', {});
apIdx = containers.Map('KeyType', 'double', 'ValueType', 'double');
taFunc = '';
TO = struct('P', '', 'N', '', 'C', '');

% growing buffers (cell rows)
fl = cell(0, 8);  tr = cell(0, 8);
regions = struct('poly', {}, 'net', {}, 'func', {});
curAp = NaN; x = 0; y = 0; interp = 1; inRegion = false; contour = zeros(0, 2);
regPolys = {};

for k = 1:numel(tok)
    t = tok{k};
    if t(1) == '%'
        body = t(2:end-1);
        cmds = strsplit(body, '*'); cmds = cmds(~cellfun(@isempty, cmds));
        if isempty(cmds), continue; end
        c1 = cmds{1};
        if startsWith(c1, 'FS')
            m = regexp(c1, 'X(\d)(\d)Y(\d)(\d)', 'tokens', 'once');
            fmtDiv = 10^str2double(m{2});
        elseif startsWith(c1, 'MO')
            if contains(c1, 'IN'), unitScale = 25.4; end
        elseif startsWith(c1, 'TF.FileFunction')
            L.fileFunction = extractAfter(c1, 'TF.FileFunction,');
        elseif startsWith(c1, 'TA.AperFunction')
            taFunc = extractAfter(c1, 'TA.AperFunction,');
        elseif startsWith(c1, 'TO.')
            m = regexp(c1, '^TO\.(\w+),(.*)$', 'tokens', 'once');
            if ~isempty(m) && isfield(TO, m{1})
                val = m{2};
                if strcmp(m{1}, 'N'), val = regexprep(val, '^/', ''); end   % KiCad sheet path
                TO.(m{1}) = val;
            end
        elseif startsWith(c1, 'TD')
            nm = extractAfter(c1, 'TD');
            if isempty(nm)
                TO = struct('P', '', 'N', '', 'C', ''); taFunc = '';
            else
                nm = erase(nm, '.');
                if strcmp(nm, 'AperFunction'), taFunc = '';
                elseif isfield(TO, nm), TO.(nm) = '';
                end
            end
        elseif startsWith(c1, 'ADD')
            m = regexp(c1, '^ADD(\d+)([A-Za-z_][A-Za-z_0-9.]*),?(.*)$', 'tokens', 'once');
            code = str2double(m{1});
            p = [];
            if ~isempty(m{3}), p = str2double(strsplit(m{3}, 'X')); end
            apert(end+1) = struct('code', code, 'type', m{2}, 'params', p * unitScale, 'func', taFunc); %#ok<AGROW>
            apIdx(code) = numel(apert);
        elseif startsWith(c1, 'LP') && contains(c1, 'C')
            warning('gerber_read:clear', '%s: clear polarity (LPC) not supported, ignored', file);
        end
        continue
    end

    w = t(1:end-1);
    if startsWith(w, 'G04'), continue; end
    if strcmp(w, 'G36'), inRegion = true; contour = zeros(0, 2); regPolys = {}; continue; end
    if strcmp(w, 'G37')
        if size(contour, 1) > 2, regPolys{end+1} = contour; end %#ok<AGROW>
        for q = 1:numel(regPolys)
            regions(end+1) = struct('poly', regPolys{q}, 'net', TO.N, 'func', taFunc); %#ok<AGROW>
        end
        inRegion = false; continue
    end
    if any(strcmp(w, {'G01', 'G1'})), interp = 1; continue; end
    if any(strcmp(w, {'G02', 'G2'})), interp = 2; continue; end
    if any(strcmp(w, {'G03', 'G3'})), interp = 3; continue; end
    if any(strcmp(w, {'G75', 'G74', 'M02', 'M2'})), continue; end

    m = regexp(w, '^D(\d+)$', 'tokens', 'once');
    if ~isempty(m) && str2double(m{1}) >= 10
        curAp = str2double(m{1}); continue
    end

    if isempty(regexp(w, '^(G0?[123])?(X-?\d+)?(Y-?\d+)?(I-?\d+)?(J-?\d+)?D0?[123]$', 'once')), continue; end
    g = regexp(w, '^G0?([123])', 'tokens', 'once');
    if ~isempty(g), interp = str2double(g{1}); end
    nx = x; ny = y; ii = 0; jj = 0;
    v = regexp(w, 'X(-?\d+)', 'tokens', 'once'); if ~isempty(v), nx = str2double(v{1}) / fmtDiv * unitScale; end
    v = regexp(w, 'Y(-?\d+)', 'tokens', 'once'); if ~isempty(v), ny = -str2double(v{1}) / fmtDiv * unitScale; end  % y down
    v = regexp(w, 'I(-?\d+)', 'tokens', 'once'); if ~isempty(v), ii = str2double(v{1}) / fmtDiv * unitScale; end
    v = regexp(w, 'J(-?\d+)', 'tokens', 'once'); if ~isempty(v), jj = -str2double(v{1}) / fmtDiv * unitScale; end
    v = regexp(w, 'D0?([123])$', 'tokens', 'once'); op = str2double(v{1});

    switch op
        case 1   % interpolate
            if interp == 1
                pts = [x y; nx ny];
            else
                pts = arcPoints(x, y, nx, ny, ii, jj, interp);
            end
            if inRegion
                if isempty(contour), contour = [x y]; end
                contour = [contour; pts(2:end, :)]; %#ok<AGROW>
            else
                wdt = apWidth(curAp);
                for q = 1:size(pts, 1) - 1
                    tr(end+1, :) = {pts(q,1), pts(q,2), pts(q+1,1), pts(q+1,2), wdt, TO.N, curAp, apFunc(curAp)}; %#ok<AGROW>
                end
            end
        case 2   % move
            if inRegion && size(contour, 1) > 2
                regPolys{end+1} = contour; %#ok<AGROW>
            end
            if inRegion, contour = [nx ny]; end
        case 3   % flash
            pinName = ''; ref = ''; pin = '';
            if ~isempty(TO.P)
                pp = strsplit(TO.P, ',');
                ref = pp{1}; if numel(pp) > 1, pin = pp{2}; end
                if numel(pp) > 2, pinName = strjoin(pp(3:end), ','); end
            end
            fl(end+1, :) = {nx, ny, curAp, ref, pin, pinName, TO.N, apFunc(curAp)}; %#ok<AGROW>
    end
    x = nx; y = ny;
end

L.apertures = apert;
L.flashes = cell2table(fl, 'VariableNames', {'x', 'y', 'code', 'ref', 'pin', 'pinName', 'net', 'func'});
L.tracks = cell2table(tr, 'VariableNames', {'x1', 'y1', 'x2', 'y2', 'width', 'net', 'code', 'func'});
L.regions = regions;

    function wd = apWidth(code)
        wd = NaN;
        if isKey(apIdx, code)
            a = apert(apIdx(code));
            if any(strcmp(a.type, {'C', 'R', 'O'})) && ~isempty(a.params), wd = a.params(1); end
        end
    end
    function f = apFunc(code)
        f = '';
        if isKey(apIdx, code), f = apert(apIdx(code)).func; end
    end
end

function pts = arcPoints(x0, y0, x1, y1, ii, jj, dirn)
% Multi-quadrant arc from (x0,y0) to (x1,y1), centre (x0+ii, y0+jj).
% dirn 2 = clockwise, 3 = counter-clockwise, in Gerber orientation. Because y
% is flipped here, the sense of rotation is flipped too.
cx = x0 + ii; cy = y0 + jj;
r = hypot(x0 - cx, y0 - cy);
a0 = atan2(y0 - cy, x0 - cx); a1 = atan2(y1 - cy, x1 - cx);
ccwInBoard = (dirn == 2);           % CW in Gerber (y up) = CCW in board (y down)
if ccwInBoard
    if a1 <= a0, a1 = a1 + 2*pi; end
else
    if a1 >= a0, a1 = a1 - 2*pi; end
end
n = max(2, ceil(abs(a1 - a0) / (pi/18)) + 1);
a = linspace(a0, a1, n)';
pts = [cx + r*cos(a), cy + r*sin(a)];
pts(1, :) = [x0 y0]; pts(end, :) = [x1 y1];
end
