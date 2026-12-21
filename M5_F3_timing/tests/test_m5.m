function tests = test_m5
%TEST_M5  Acceptance tests for M5 (F3, FR-3.1 to FR-3.6).
tests = functiontests(localfunctions);
end

function setupOnce(tc)
tc.TestData.p = params_board();
tc.TestData.t = params_timing(tc.TestData.p);
end

function test_fr31_timerIsr(tc)
t = tc.TestData.t;
S = phase_series(t, 60, 0);
verifyLessThanOrEqual(tc, max(abs(S.interval - t.esp.Tfsync)), 2*t.esp.isrJit + 1e-12);
verifyEqual(tc, S.ppsMinusFsync, t.esp.pinSkew*ones(size(S.pps)), 'AbsTol', 1e-12);
P = phase_series(t, 600, 10);
verifyEqual(tc, P.drift(end), 600*10e-6, 'AbsTol', 2e-6);   % 6 ms after 10 min
end

function test_fr32_triggerPathHandCalc(tc)
t = tc.TestData.t;
[ton, toff, d] = trigger_path(t);
verifyEqual(tc, d.IB1(1), (t.q.Vfsync - 0.7)/1000, 'RelTol', 1e-9);
verifyLessThan(tc, d.forcedBeta(1), min(t.q.hFE));        % deep saturation
verifyTrue(tc, all(ton > 10e-9 & ton < 100e-9));           % tens of ns
verifyTrue(tc, all(toff > 100e-9 & toff < 1e-6));          % storage dominates
end

function test_fr33_wireDelaysFromM4(tc)
t = tc.TestData.t;
verifyTrue(tc, all(t.wire.t50 > 0 & t.wire.t50 < 1e-9));
end

function test_fr34_skewMonteCarlo(tc)
t = tc.TestData.t;
tic; R = skew_mc(t); el = toc;
verifyTrue(tc, R.pass);
verifyLessThan(tc, prctile(R.boardOn, 99.7), t.mc.skewTarget);
verifyLessThan(tc, el, 300);                               % NFR-5
end

function test_fr35_gprmc(tc)
G = gprmc_check(tc.TestData.t);
verifyEqual(tc, G.dur, 0.075, 'AbsTol', 1e-9);
verifyTrue(tc, G.pass);
end

function test_fr36_line1SimscapeVsHand(tc)
t = tc.TestData.t;
L = line1_rc(t);
verifyEqual(tc, L.tFall, 1.42e-6, 'RelTol', 0.10);         % PRD hand calc ~1 us tau
verifyEqual(tc, L.tRise, 65e-6,   'RelTol', 0.10);         % PRD hand calc ~65 us
mf = fullfile(tempdir, 'camsync_line1_test.slx');
S = line1_model(t, mf);
verifyEqual(tc, S.tFall, L.tFall, 'RelTol', 0.10);
verifyEqual(tc, S.tRise, L.tRise, 'RelTol', 0.10);
end
