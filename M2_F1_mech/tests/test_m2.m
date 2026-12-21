classdef test_m2 < matlab.unittest.TestCase
    % M2 acceptance tests (PRD v0.4: FR-1.1 1.2 1.4 1.6 1.9 1.10)
    properties
        p, q, board
    end
    methods (TestClassSetup)
        function load(tc)
            mdir = fileparts(fileparts(mfilename('fullpath')));
            root = fileparts(mdir);
            addpath(fullfile(root, 'data'), fullfile(root, 'M1_F2_gerber'), mdir);
            tc.p = params_board(); tc.q = params_mech();
            S = load(tc.p.boardMat); tc.board = S.board;
        end
    end
    methods (Test)
        function fr11_plateMass(tc)
            A = board_assembly(tc.board, tc.q);
            bare = prod([tc.board.size 1.6]) * 1e-3 * tc.q.fr4Density;      % g
            tc.verifyEqual(A.pcbMass * 1e3, bare + tc.q.copperMass, 'AbsTol', 1e-6);
            tc.verifyEqual(bare, 57.3, 'AbsTol', 0.2);                        % PRD 6.1: about 57 g
        end
        function fr12_mountFrames(tc)
            G = deck_geometry(tc.board, tc.q);
            d = G.holes - [tc.q.place.boardX0 tc.q.place.boardY0];
            tc.verifyEqual(sortrows(d), sortrows(tc.p.expect.mountHoles), 'AbsTol', 0.01);
        end
        function fr14_inertiaValid(tc)
            A = board_assembly(tc.board, tc.q);
            e = eig(A.inertia);
            tc.verifyGreaterThan(min(e), 0);
            tc.verifyLessThanOrEqual(max(e), sum(e) - max(e) + 1e-12);        % triangle inequality
        end
        function fr16_staticEquilibrium(tc)
            % sum of stand-off forces equals the weight (Simscape model)
            f = fullfile(tc.p.dir.M2, 'camsync_mount.slx');
            mdl = build_mount_model(tc.board, tc.q, 'bushing', f);
            o = sim(Simulink.SimulationInput(mdl).setVariable('vibA', [0;0;0]).setVariable('vibF', 1) ...
                .setVariable('vibG0', [0;0;-9.80665]).setModelParameter('StopTime', '0.05'));
            F = zeros(4, 3);
            for k = 1:4, F(k, :) = reshape(o.(sprintf('F%d', k)).Data(:, :, end), 1, []); end
            A = board_assembly(tc.board, tc.q);
            tc.verifyEqual(abs(sum(F(:, 3))), A.mass * 9.80665, 'RelTol', 1e-3);
            tc.verifyLessThan(abs(sum(F(:, 1:2))), 1e-6);
        end
        function fr16_modesMatchHandCalc(tc)
            fn = mount_modes(tc.board, tc.q);
            A = board_assembly(tc.board, tc.q);
            fz = sqrt(4 * tc.q.mount.kAxial / A.mass) / (2*pi);
            tc.verifyLessThan(min(abs(fn - fz)) / fz, 0.05);
        end
        function fr19_clearanceTable(tc)
            R = clearance_check(tc.board, tc.q);
            tc.verifyEqual(height(R.table), numel(tc.q.plug.scen));
            tc.verifyTrue(all(R.table.camToBoxPlan > 0), 'J1-J4 must not sit under the LiDAR box');
            tc.verifyGreaterThan(min(R.table.minClearUnderBox), 0);
        end
        function step_standoffsMatchHoles(tc)
            % the confirmed STEP's stand-offs sit on the Gerber mounting holes
            S = tc.q.step.solids; so = S(contains(S.solid, '스탠드오프') & S.Z0 < 1, :);
            c = [(so.X0 + so.X1)/2, (so.Y0 + so.Y1)/2];
            G = deck_geometry(tc.board, tc.q);
            d = min(pdist2(c, G.holes), [], 2);
            tc.verifyEqual(numel(d), 4);
            tc.verifyLessThan(max(d), 0.2);
        end
        function step_noInterference(tc)
            I = step_interference(tc.board, tc.q);
            tc.verifyGreaterThan(I.minGap, 0);
            tc.verifyGreaterThan(I.bodyGap, 0);
        end
        function fr110_deckFits(tc)
            G = deck_geometry(tc.board, tc.q);
            tc.verifyLessThan(G.xWall + tc.q.deck.partition(3), tc.q.deck.base(1));
            tc.verifyGreaterThanOrEqual(tc.q.place.boardY0, 0);
            tc.verifyLessThanOrEqual(tc.q.place.boardY0 + tc.board.size(2), tc.q.deck.base(2));
        end
    end
end
