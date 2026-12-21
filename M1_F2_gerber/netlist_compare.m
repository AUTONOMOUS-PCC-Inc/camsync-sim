function R = netlist_compare(board, netFile)
%NETLIST_COMPARE  Compare board connectivity with a KiCad netlist (s-expression).
%   R = netlist_compare(board, netFile) returns a struct with
%     .nBoardNets .nSchNets .missing (nets on board not in schematic)
%     .extra (schematic nets not on board) .diff (table of differing members)
%     .unconnectedOk  true if every 'N/C' board pad is unconnected in the schematic
%     .ok             true when everything matches
txt = fileread(netFile);
blocks = regexp(txt, '\(net \(code "?\d+"?\) \(name "([^"]*)"\)(.*?)(?=\(net \(code|\)\s*\)\s*$)', 'tokens');
sch = containers.Map();
for k = 1:numel(blocks)
    nm = regexprep(blocks{k}{1}, '^/', '');
    nodes = regexp(blocks{k}{2}, '\(node \(ref "([^"]+)"\) \(pin "([^"]+)"', 'tokens');
    m = cellfun(@(c) [c{1} '-' c{2}], nodes, 'UniformOutput', false);
    sch(nm) = sort(m);
end
P = board.pads;
mem = strcat(P.ref, '-', P.pin);
bn = setdiff(unique(P.net), {'N/C', ''});
diffRows = cell(0, 3); missing = {};
for k = 1:numel(bn)
    b = sort(mem(strcmp(P.net, bn{k})))';
    if ~isKey(sch, bn{k}), missing{end+1} = bn{k}; continue; end %#ok<AGROW>
    s = sch(bn{k});
    if ~isequal(b, s)
        diffRows(end+1, :) = {bn{k}, strjoin(setdiff(b, s), ' '), strjoin(setdiff(s, b), ' ')}; %#ok<AGROW>
    end
end
schNames = keys(sch);
named = schNames(~startsWith(schNames, 'unconnected-') & ~startsWith(schNames, 'Net-('));
extra = setdiff(named, bn);
% unconnected pads
nc = mem(strcmp(P.net, 'N/C'));
ncOk = true;
for k = 1:numel(schNames)
    s = sch(schNames{k});
    if any(ismember(nc, s)) && ~startsWith(schNames{k}, 'unconnected-'), ncOk = false; end
end
R.nBoardNets = numel(bn); R.nSchNets = numel(named);
R.missing = missing; R.extra = extra;
R.diff = cell2table(diffRows, 'VariableNames', {'net', 'onlyBoard', 'onlySchematic'});
R.unconnectedOk = ncOk;
R.ok = isempty(missing) && isempty(extra) && isempty(diffRows) && ncOk;
end
