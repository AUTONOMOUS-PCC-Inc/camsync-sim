function D = drill_read(file)
%DRILL_READ  Read an Excellon drill file (KiCad decimal metric format).
%   D = drill_read(file) returns a struct with
%     .file, .plated (true/false from TF.FileFunction)
%     .tools  table: tool dia func
%     .holes  table: x y dia tool func     (board frame: y down, mm)

txt = splitlines(fileread(file));
plated = true; unitScale = 1;
tools = cell(0, 3); holes = cell(0, 5);
toolDia = containers.Map('KeyType', 'double', 'ValueType', 'double');
toolFn = containers.Map('KeyType', 'double', 'ValueType', 'any');
pendingFn = ''; cur = NaN; inHeader = false;

for k = 1:numel(txt)
    s = strtrim(txt{k});
    if isempty(s), continue; end
    if startsWith(s, 'M48'), inHeader = true; continue; end
    if contains(s, 'TF.FileFunction')
        plated = ~contains(s, 'NonPlated');
        continue
    end
    if contains(s, 'TA.AperFunction')
        pendingFn = strtrim(extractAfter(s, 'TA.AperFunction,'));
        continue
    end
    if startsWith(s, ';'), continue; end
    if strcmp(s, 'INCH') || startsWith(s, 'INCH,'), unitScale = 25.4; continue; end
    if strcmp(s, '%') || strcmp(s, 'M95'), inHeader = false; continue; end
    m = regexp(s, '^T(\d+)C([\d.]+)', 'tokens', 'once');
    if inHeader && ~isempty(m)
        t = str2double(m{1}); dia = str2double(m{2}) * unitScale;
        toolDia(t) = dia; toolFn(t) = pendingFn;
        tools(end+1, :) = {t, dia, pendingFn}; %#ok<AGROW>
        pendingFn = '';
        continue
    end
    m = regexp(s, '^T(\d+)$', 'tokens', 'once');
    if ~isempty(m), cur = str2double(m{1}); continue; end
    m = regexp(s, '^X(-?[\d.]+)Y(-?[\d.]+)$', 'tokens', 'once');
    if ~isempty(m)
        holes(end+1, :) = {str2double(m{1}) * unitScale, -str2double(m{2}) * unitScale, ...
                           toolDia(cur), cur, toolFn(cur)}; %#ok<AGROW>
        continue
    end
    if contains(s, 'G85')
        error('drill_read:slot', '%s: routed slots (G85) are not supported', file);
    end
end

D.file = file; D.plated = plated;
D.tools = cell2table(tools, 'VariableNames', {'tool', 'dia', 'func'});
D.holes = cell2table(holes, 'VariableNames', {'x', 'y', 'dia', 'tool', 'func'});
end
