function info = gerber_simplify(inFile, outFile)
%GERBER_SIMPLIFY  FR-2.8: rewrite a KiCad copper Gerber without aperture macros.
%   Every flash of a RoundRect macro aperture becomes a G36/G37 region (rounded rectangle polygon),
%   the %AM block and the macro %AD lines are removed. Everything else is copied unchanged.
%   Purpose: RF PCB Toolbox gerberRead does not support aperture macros (AM).
%   info.macroFlashes  number of flashes converted, info.removedApertures  D codes removed
txt = splitlines(fileread(inFile));
out = strings(0, 1);
fmtDiv = 1e6; macro = containers.Map('KeyType', 'double', 'ValueType', 'any');
inAM = false; cur = NaN; x = 0; y = 0; nConv = 0; skipSel = false;
for k = 1:numel(txt)
    s = strtrim(txt{k});
    if inAM
        if endsWith(s, '%'), inAM = false; end
        continue
    end
    if startsWith(s, '%AMRoundRect')
        inAM = ~endsWith(s, '%'); continue
    end
    m = regexp(s, '^%FSLAX(\d)(\d)Y\d\d\*%$', 'tokens', 'once');
    if ~isempty(m), fmtDiv = 10^str2double(m{2}); end
    m = regexp(s, '^%ADD(\d+)RoundRect,([^*]*)\*%$', 'tokens', 'once');
    if ~isempty(m)
        macro(str2double(m{1})) = str2double(strsplit(m{2}, 'X'));
        continue
    end
    m = regexp(s, '^D(\d+)\*$', 'tokens', 'once');
    if ~isempty(m) && str2double(m{1}) >= 10
        cur = str2double(m{1}); skipSel = isKey(macro, cur);
        if skipSel, continue; end
        out(end+1) = string(txt{k}); continue %#ok<AGROW>
    end
    if ~isempty(regexp(s, '^(G0?[123])?(X-?\d+)?(Y-?\d+)?(I-?\d+)?(J-?\d+)?D0?[123]\*$', 'once'))
        v = regexp(s, 'X(-?\d+)', 'tokens', 'once'); if ~isempty(v), x = str2double(v{1}); end
        v = regexp(s, 'Y(-?\d+)', 'tokens', 'once'); if ~isempty(v), y = str2double(v{1}); end
        if endsWith(s, 'D03*') && skipSel
            p = macro(cur); r = p(1); c = reshape(p(2:9), 2, 4)';
            P = rr(min(c), max(c), r) * fmtDiv + [x y];
            out(end+1) = "G36*"; out(end+1) = "G01*"; %#ok<AGROW>
            out(end+1) = sprintf('X%dY%dD02*', round(P(1,1)), round(P(1,2))); %#ok<AGROW>
            for q = 2:size(P, 1), out(end+1) = sprintf('X%dY%dD01*', round(P(q,1)), round(P(q,2))); end %#ok<AGROW>
            out(end+1) = "G37*"; %#ok<AGROW>
            out(end+1) = sprintf('X%dY%dD02*', round(x), round(y)); %#ok<AGROW>   % restore current point
            nConv = nConv + 1;
            continue
        end
    end
    out(end+1) = string(txt{k}); %#ok<AGROW>
end
writelines(out, outFile);
info.macroFlashes = nConv; info.removedApertures = cell2mat(keys(macro));
end

function P = rr(lo, hi, r)
cs = [hi(1) hi(2); lo(1) hi(2); lo(1) lo(2); hi(1) lo(2)]; st = [0 pi/2 pi 3*pi/2];
P = zeros(0, 2);
for k = 1:4
    t = linspace(st(k), st(k) + pi/2, 7)'; P = [P; cs(k, :) + r * [cos(t) sin(t)]]; %#ok<AGROW>
end
P(end+1, :) = P(1, :);
end
