classdef test_m1 < matlab.unittest.TestCase
    % M1 acceptance tests for F2 (PRD v0.4, FR-2.1 - 2.5, 2.7).
    properties
        p
        board
    end
    methods (TestClassSetup)
        function load(tc)
            mdir = fileparts(fileparts(mfilename('fullpath')));
            addpath(fullfile(fileparts(mdir), 'data'), mdir);
            tc.p = params_board();
            tc.board = build_board(tc.p.gerberDir);
        end
    end
    methods (Test)
        function fr21_allLayersRead(tc)
            for L = {'F_Cu', 'B_Cu', 'F_Mask', 'B_Mask', 'F_Silk', 'B_Silk', 'Edge'}
                tc.verifyTrue(isfield(tc.board.layers, L{1}), L{1});
            end
        end
        function fr21_outline(tc)
            tc.verifyEqual(tc.board.size, tc.p.expect.size, 'AbsTol', 0.01);
            tc.verifyEqual(tc.board.outline(1, :), tc.board.outline(end, :), 'AbsTol', 1e-3, 'outline closed');
        end
        function fr22_drills(tc)
            H = tc.board.holes;
            tc.verifyEqual(sum(H.plated), tc.p.expect.nPTH);
            tc.verifyEqual(numel(unique(H.dia(H.plated))), tc.p.expect.nPTHTools);
            M = H(~H.plated, :);
            tc.verifyEqual(height(M), tc.p.expect.nNPTH);
            tc.verifyEqual(sortrows([M.x M.y]), sortrows(tc.p.expect.mountHoles), 'AbsTol', 0.01);
            tc.verifyEqual(M.dia, repmat(tc.p.expect.mountDia, 4, 1), 'AbsTol', 1e-6);
        end
        function fr23_counts(tc)
            tc.verifyEqual(height(tc.board.components), tc.p.expect.nComponents);
            tc.verifyEqual(height(tc.board.pads), tc.p.expect.nPads);
            tc.verifyEqual(height(tc.board.nets), tc.p.expect.nNets);
        end
        function fr23_padsBothSides(tc)
            % every component is through-hole: each pad must appear on both copper layers
            tc.verifyTrue(all(strcmp(tc.board.pads.side, 'both')));
        end
        function fr25_netlistMatchesSchematic(tc)
            R = netlist_compare(tc.board, tc.p.refNetlist);
            tc.verifyEmpty(R.missing); tc.verifyEmpty(R.extra);
            tc.verifyEqual(height(R.diff), 0); tc.verifyTrue(R.unconnectedOk);
        end
        function fr27_netStats(tc)
            N = tc.board.nets;
            tc.verifyEqual(N.len(strcmp(N.net, 'FSYNC')), 128.0, 'AbsTol', 0.5);
            tc.verifyTrue(all(cellfun(@(w) all(w >= 0.25 - 1e-6), N.widths(~strcmp(N.net, 'GND')))));
            tc.verifyGreaterThan(height(tc.board.coupling), 0);
            % fab spec: back side has 215 mm of tracks and 30 vias
            tc.verifyEqual(sum(N.lenB), 215, 'AbsTol', 1);
            tc.verifyEqual(height(tc.board.vias), 30);
        end
    end
end
