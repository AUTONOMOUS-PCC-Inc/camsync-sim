classdef test_m3 < matlab.unittest.TestCase
    % M3 acceptance tests (PRD v0.4: FR-2.6, FR-2.8)
    properties
        p, d, board, R
    end
    methods (TestClassSetup)
        function load(tc)
            mdir = fileparts(fileparts(mfilename('fullpath'))); root = fileparts(mdir);
            addpath(fullfile(root, 'data'), fullfile(root, 'M1_F2_gerber'), mdir);
            tc.p = params_board(); tc.d = params_dfm();
            S = load(tc.p.boardMat); tc.board = S.board;
            tc.R = check_dfm(tc.board, tc.d);
        end
    end
    methods (Test)
        function fr26_allSpecItemsPass(tc)
            tc.verifyTrue(all(tc.R.summary.pass), strjoin(tc.R.summary.item(~tc.R.summary.pass)', ', '));
        end
        function fr26_noClearanceViolation(tc)
            tc.verifyEqual(height(tc.R.violations), 0);
        end
        function fr26_gapEngineSanity(tc)
            % two 1 mm squares 0.3 mm apart -> 0.3; overlapping -> 0
            A = [0 0; 1 0; 1 1; 0 1; 0 0];
            tc.verifyEqual(poly_distance(A, A + [1.3 0]), 0.3, 'AbsTol', 1e-9);
            [g, ov] = poly_distance(A, A + [0.5 0.5]); tc.verifyEqual(g, 0); tc.verifyTrue(ov);
        end
        function fr26_camConnectors(tc)
            C = tc.R.cam;
            tc.verifyEqual(height(C), 32);
            tc.verifyEqual(C.drill, repmat(1.3, 32, 1), 'AbsTol', 1e-9);
        end
        function fr26_connectorEnvelope(tc)
            [T, env] = connector_check(tc.board, tc.d);
            tc.verifyEqual(env.rowLen, 24.5, 'AbsTol', 1e-6);
            tc.verifyEqual(T.pitch{1}, 'ok');
            tc.verifyTrue(startsWith(T.pinInHole{1}, 'diag 1.13'));
        end
        function fr28_simplifiedGerberHasNoMacros(tc)
            src = tc.board.layers.F_Cu.file; dst = [tempname '.gtl'];
            info = gerber_simplify(src, dst);
            G0 = gerber_read(src); G1 = gerber_read(dst);
            tc.verifyGreaterThan(info.macroFlashes, 0);
            tc.verifyFalse(any(strcmp({G1.apertures.type}, 'RoundRect')));
            tc.verifyEqual(height(G1.flashes), height(G0.flashes) - info.macroFlashes);
            tc.verifyEqual(numel(G1.regions), numel(G0.regions) + info.macroFlashes);
            tc.verifyEqual(height(G1.tracks), height(G0.tracks));
            delete(dst);
        end
    end
end
