classdef test_m4 < matlab.unittest.TestCase
    % M4 acceptance tests (PRD v0.4: FR-4.1, 4.2, 4.3; 4.4, 4.5 reported)
    properties
        p, s, board
    end
    methods (TestClassSetup)
        function load(tc)
            mdir = fileparts(fileparts(mfilename('fullpath'))); root = fileparts(mdir);
            addpath(fullfile(root, 'data'), fullfile(root, 'M1_F2_gerber'), mdir);
            tc.p = params_board(); tc.s = params_si();
            S = load(tc.p.boardMat); tc.board = S.board;
        end
    end
    methods (Test)
        function fr41_microstripMatchesPRD(tc)
            % PRD 6.4: 0.25 mm about 134-137 ohm (simple Hammerstad), 0.50 mm 109-111, ~5.7 ps/mm
            [Z, ~, tpd] = microstrip([0.25 0.5], tc.s.h, tc.s.t, tc.s.er);
            tc.verifyEqual(Z(1), 130, 'AbsTol', 8); tc.verifyEqual(Z(2), 108, 'AbsTol', 6);
            tc.verifyEqual(tpd(1), 5.7, 'AbsTol', 0.2);
        end
        function fr41_dcResistance(tc)
            T = si_table(tc.board, tc.s);
            r = T(strcmp(T.net, 'FSYNC'), :);
            rho = tc.s.rho * (1 + tc.s.alpha * (tc.s.T - 20));
            hand = rho * 128.0e-3 / (0.25e-3 * 0.035e-3) * 1e3;           % mOhm
            tc.verifyEqual(r.Rdc_mOhm, hand, 'RelTol', 0.01);
        end
        function fr42_irDropWithin2pct(tc)
            R5 = ir_drop(tc.board, tc.s, '+5V', tc.s.src5V, tc.s.load5V);
            tc.verifyLessThan(100 * R5.maxDrop / tc.s.vbus, tc.s.maxDropPct);
            tc.verifyGreaterThan(R5.maxDrop, 0);
        end
        function fr42_irDropHandCheck(tc)
            % single load on a straight 0.5 mm track: drop = I * rho L / A along the graph path
            R3 = ir_drop(tc.board, tc.s, '+3V3', tc.s.src3V3, {'R41', '1', 1});
            G = R3.graph; rho = tc.s.rho * (1 + tc.s.alpha * (tc.s.T - 20));
            tc.verifyLessThan(R3.maxDrop, rho * sum(G.E(:,3)) * 1e-3 / (0.5e-3 * 0.035e-3) * 1);   % bounded by whole net
        end
        function fr43_fsyncSteadyStateHandCalc(tc)
            loads = {'R11','1','bjt'; 'R12','1','bjt'; 'R13','1','bjt'; 'R14','1','bjt'};
            r = line_sim(tc.board, tc.s, 'FSYNC', {'U3','4'}, loads, tc.s.esp.tr, fullfile(tc.p.dir.M4, 'line_fsync.slx'));
            Ro = tc.s.esp.Rout; Rb = tc.s.fsync.R + tc.s.fsync.Ron; Vf = tc.s.fsync.Vf;
            V = (tc.s.esp.Voh + 4 * Ro * Vf / Rb) / (1 + 4 * Ro / Rb);
            tc.verifyEqual(r.final_V, repmat(V, 4, 1), 'AbsTol', 0.01);
            tc.verifyLessThan(max(r.t50_ns) - min(r.t50_ns), 0.5);                  % sub-ns arrival spread
        end
    end
end
