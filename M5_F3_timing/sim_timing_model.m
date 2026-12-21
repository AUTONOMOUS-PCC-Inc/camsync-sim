function E = sim_timing_model(t, mdlFile, rebuild)
%SIM_TIMING_MODEL  Run the Simulink model and return rising-edge times.
if nargin < 3, rebuild = true; end
ws = warning('off', 'Simulink:blocks:TDelayTimeTooSmall');   % ns delays < 1 us step, expected
cleanup = onCleanup(@() warning(ws));
[~, mdl] = fileparts(mdlFile);
if rebuild || ~isfile(mdlFile), build_timing_model(t, mdlFile); else, load_system(mdlFile); end
out = sim(mdl);
x = out.sig;  tt = out.tout;
E.names = {'FSYNC','Q1','Q2','Q3','Q4','EXP1','EXP2','EXP3','EXP4','PPS','PPS_J5','GPRMC_TX'};
E.t = tt;  E.x = x;
E.rise = cell(1,12);  E.fall = cell(1,12);
for j = 1:12
    E.rise{j} = crossings(tt, x(:,j), 0.5, +1);
    E.fall{j} = crossings(tt, x(:,j), 0.5, -1);
end
close_system(mdl, 0);
end

function tc = crossings(tt, y, lvl, dir)
s = y - lvl;
if dir > 0, k = find(s(1:end-1) < 0 & s(2:end) >= 0);
else,       k = find(s(1:end-1) >= 0 & s(2:end) < 0); end
tc = tt(k) + (tt(k+1) - tt(k)) .* (0 - s(k)) ./ (s(k+1) - s(k));
end
