function tests = test_m6
%TEST_M6  Acceptance tests for M6 (FR-3.7, FR-4.6, FR-1.8, FR-2.8 check).
%  FR-4.6 and FR-1.8 read reports/m6_results.mat: run run_m6 first.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
p = params_board();
tc.TestData.p = p;  tc.TestData.t = params_timing(p);
x = params_ext(p);  x.cParam = '2';  tc.TestData.x = x;
B = load(p.boardMat);  tc.TestData.board = B.board;
tc.TestData.R = load(fullfile(p.dir.M6, 'reports', 'm6_results.mat'));
end

function test_fr37_spiceVsBehavioural(tc)
t = tc.TestData.t;  x = tc.TestData.x;  Ri = x.cam.Rint(2);
Q = trigger_ckt(x, t, Ri, fullfile(tempdir, 'camsync_trigger_test.slx'));
Ihand = (t.q.VBUS - x.cam.Vf - 0.2)/(t.q.R3 + Ri);
verifyEqual(tc, Q.Ion, Ihand, 'RelTol', 0.15);
tb = t;  tb.q.R3 = t.q.R3 + Ri;  [on5, off5] = trigger_path(tb);
verifyEqual(tc, Q.ton + t.wire.t50(1), on5(1), 'RelTol', 0.5);    % same order
verifyEqual(tc, Q.toff + t.wire.t50(1), off5(1), 'RelTol', 0.5);
verifyLessThan(tc, Q.ton, Q.toff);                                 % storage dominates
end

function test_fr28_gerberReadSimplified(tc)
sd = fullfile(tc.TestData.p.dir.M3, 'reports', 'simplified');
G = gerberRead(fullfile(sd, 'camsync-F_Cu.gtl'), fullfile(sd, 'camsync-B_Cu.gbl'));
verifyClass(tc, G, 'PCBReader');
end

function test_fr46_momMatchesLineModel(tc)
E = tc.TestData.R.em46;
verifyLessThan(tc, max(E.magErr_Z128), 0.03);
verifyLessThan(tc, max(E.phaseErr_deg_Z128), 5);
end

function test_fr18_femModes(tc)
R = tc.TestData.R;  x = tc.TestData.x;  f = R.fem;
verifyLessThan(tc, abs(f.fn_Hmax4mm_Hz(1)/f.fn_Hmax6mm_Hz(1) - 1), 0.05);   % mesh convergence
% corner-point-supported square plate, lower bound: lambda 7.1 / (2 pi a^2) sqrt(D / rho h)
a = (132.05 - 7.05)*1e-3;  D = x.fem.E*x.fem.t^3/(12*(1 - x.fem.nu^2));
mh = R.res.fem.massTotal/(0.1391^2);
fLow = 7.1/(2*pi*a^2)*sqrt(D/mh);
verifyGreaterThan(tc, f.fn_Hmax4mm_Hz(1), fLow);
verifyLessThan(tc, f.fn_Hmax4mm_Hz(1), 4*fLow);
end

function test_fr18_staticWithinLimits(tc)
R = tc.TestData.R.res.fem;  x = tc.TestData.x;
w1 = 2*pi*R.fn(1);
verifyEqual(tc, R.uzMax, x.fem.nG*x.fem.g/w1^2, 'RelTol', 1.0);   % single-mode estimate, factor 2
verifyLessThan(tc, R.vmMax, x.fem.sigmaAllow);
end
