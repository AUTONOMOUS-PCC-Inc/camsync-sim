function fig = board_plot(board, varargin)
%BOARD_PLOT  Plot copper, drills and outline of the board model.
%   board_plot(board)                      both copper layers, component labels
%   board_plot(board, 'Layer', 'F_Cu')     one layer ('F_Cu', 'B_Cu', 'both')
%   board_plot(board, 'Net', 'FSYNC')      highlight one or more nets (char or cellstr)
%   board_plot(board, 'Silk', true)        add front silkscreen
%   board_plot(..., 'File', 'out.png')     save the figure
ip = inputParser;
ip.addParameter('Layer', 'both'); ip.addParameter('Net', {}); ip.addParameter('Silk', false);
ip.addParameter('File', ''); ip.addParameter('Labels', true); ip.addParameter('Visible', 'on');
ip.parse(varargin{:}); o = ip.Results;
hl = cellstr(o.Net);

fig = figure('Color', 'w', 'Position', [80 80 900 900], 'Visible', o.Visible);
try, theme(fig, 'light'); catch, end
ax = axes(fig, 'Color', 'w'); hold(ax, 'on'); axis(ax, 'equal'); set(ax, 'YDir', 'reverse');
xlabel(ax, 'x [mm]'); ylabel(ax, 'y [mm] (down)');
fill(ax, board.outline(:,1), board.outline(:,2), [0.93 0.95 0.92], 'EdgeColor', [0.2 0.2 0.2]);

lay = {'B_Cu', 'F_Cu'};
if ~strcmp(o.Layer, 'both'), lay = {o.Layer}; end
col.F_Cu = [0.80 0.35 0.25]; col.B_Cu = [0.30 0.45 0.80];
for k = 1:numel(lay)
    L = board.layers.(lay{k}); c = col.(lay{k});
    for r = 1:numel(L.regions)
        P = L.regions(r).poly;
        fill(ax, P(:,1), P(:,2), c, 'FaceAlpha', 0.18, 'EdgeColor', 'none');
    end
    T = L.tracks;
    isH = ismember(T.net, hl);
    plotSegs(ax, T(~isH, :), c, 0.55);
    if any(isH), plotSegs(ax, T(isH, :), [0.95 0.75 0.05], 1); end
end
% pads
P = board.pads; isH = ismember(P.net, hl);
for k = 1:height(P)
    c = [0.55 0.55 0.55]; if isH(k), c = [0.95 0.75 0.05]; end
    rectangle(ax, 'Position', [P.x(k) - P.sx(k)/2, P.y(k) - P.sy(k)/2, P.sx(k), P.sy(k)], ...
        'Curvature', double(~strcmp(P.shape{k}, 'R')) * [1 1] * 0.6, 'FaceColor', c, 'EdgeColor', 'none');
end
% holes
H = board.holes;
for k = 1:height(H)
    c = 'w'; if ~H.plated(k), c = [0.1 0.1 0.1]; end
    rectangle(ax, 'Position', [H.x(k) - H.dia(k)/2, H.y(k) - H.dia(k)/2, H.dia(k), H.dia(k)], ...
        'Curvature', [1 1], 'FaceColor', c, 'EdgeColor', [0.3 0.3 0.3], 'LineWidth', 0.3);
end
if o.Silk && isfield(board.layers, 'F_Silk')
    S = board.layers.F_Silk.tracks;
    plotSegs(ax, S, [0.1 0.1 0.1], 0.8);
end
if o.Labels
    C = board.components;
    for k = 1:height(C)
        text(ax, C.xc(k), C.ymin(k) - 1.2, C.ref{k}, 'HorizontalAlignment', 'center', ...
            'FontSize', 7, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.35]);
    end
end
ttl = sprintf('%s  (%s)', 'camsync rev B', o.Layer);
if ~isempty(hl), ttl = [ttl '  highlight: ' strjoin(hl, ', ')]; end
title(ax, ttl, 'Interpreter', 'none');
xlim(ax, [-3 board.size(1) + 3]); ylim(ax, [-3 board.size(2) + 3]);
if ~isempty(o.File), exportgraphics(fig, o.File, 'Resolution', 150); end
end

function plotSegs(ax, T, c, alpha)
if isempty(T), return; end
w = T.width; w(isnan(w)) = 0.1;
[uw, ~, iw] = unique(round(w, 3));
for k = 1:numel(uw)
    s = T(iw == k, :);
    X = [s.x1 s.x2 nan(height(s), 1)]'; Y = [s.y1 s.y2 nan(height(s), 1)]';
    lw = max(0.5, uw(k) * 72 / 25.4 * 900 / 150 * 0.9);     % approx. true width at default size
    plot(ax, X(:), Y(:), '-', 'Color', [c alpha], 'LineWidth', lw);
end
end
