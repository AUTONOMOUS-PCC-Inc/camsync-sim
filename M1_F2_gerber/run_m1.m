%RUN_M1  M1 - Gerber -> board.mat, plots, netlist check (FR-2.1 - 2.5, 2.7).
p = params_board();
out = fullfile(p.dir.M1, 'reports'); if ~exist(out, 'dir'), mkdir(out); end
t0 = tic;
board = build_board(p.gerberDir, p.boardMat);
fprintf('M1  board.mat  %d parts, %d pads, %d nets, %d holes  (%.1f s)\n', ...
    height(board.components), height(board.pads), height(board.nets), height(board.holes), toc(t0));
R = netlist_compare(board, p.refNetlist);
fprintf('M1  netlist vs schematic: %s (board %d nets, schematic %d)\n', string(R.ok), R.nBoardNets, R.nSchNets);
board_plot(board, 'File', fullfile(out, 'f2_board_both.png'), 'Visible', 'off');
board_plot(board, 'Layer', 'F_Cu', 'Net', {'FSYNC'}, 'File', fullfile(out, 'f2_fsync.png'), 'Visible', 'off');
board_plot(board, 'Layer', 'F_Cu', 'Silk', true, 'Labels', false, 'File', fullfile(out, 'f2_front_silk.png'), 'Visible', 'off');
close all
writetable(board.nets(:, {'net', 'nPads', 'lenF', 'lenB', 'len', 'nVias'}), fullfile(out, 'f2_nets.csv'));
writetable(board.coupling, fullfile(out, 'f2_coupling.csv'));
