%RUN_M6  M6 extensions: FR-3.7 (Simscape Electrical), FR-4.6 (RF PCB Toolbox),
%  FR-1.8 (PDE Toolbox). The MoM runs take minutes; their results are cached in
%  reports/m6_em_cache.mat. Delete that file to recompute.
warning('off', 'Simulink:Engine:MdlFileShadowing');
p = params_board();  t = params_timing(p);  x = params_ext(p);  x.cParam = '2';
rep = fullfile(p.dir.M6, 'reports');  if ~isfolder(rep), mkdir(rep); end
B = load(p.boardMat);  board = B.board;

%% FR-3.7 transistor-level trigger vs M5 behavioural model
n = numel(x.cam.Rint);  Q = cell(1, n);
row = zeros(n, 7);
for k = 1:n
    Q{k} = trigger_ckt(x, t, x.cam.Rint(k), fullfile(p.dir.M6, 'camsync_trigger_q.slx'));
    tb = t;  tb.q.R3 = t.q.R3 + x.cam.Rint(k);         % same LED current in the behavioural model
    [on5, off5] = trigger_path(tb);
    w = t.wire.t50(1);                                 % add the wire delay to the circuit result
    row(k,:) = [x.cam.Rint(k), Q{k}.Ion*1e3, (Q{k}.ton + w)*1e9, on5(1)*1e9, (Q{k}.toff + w)*1e9, off5(1)*1e9, Q{k}.tstorage*1e9];
end
q37 = array2table(row, 'VariableNames', {'Rint_ohm','I_LED_mA','ton_spice_ns','ton_M5_ns','toff_spice_ns','toff_M5_ns','storage_spice_ns'});
q37 = addvars(q37, x.cam.case.', 'Before', 1, 'NewVariableNames', 'case');
disp(q37);  writetable(q37, fullfile(rep, 'm6_trigger_spice.csv'));

%% FR-4.6 EM: line impedance, FSYNC net
cache = fullfile(rep, 'm6_em_cache.mat');
if isfile(cache), C = load(cache); else, C = struct(); end
d = dielectric('Name','FR4', 'EpsilonR',x.em.er, 'LossTangent',x.em.tand, 'Thickness',x.em.h);
if ~isfield(C, 'z0')
    C.z0 = zeros(1, 2);  wv = [0.25 0.5]*1e-3;
    for k = 1:2
        m = microstripLine('Width',wv(k), 'Height',x.em.h, 'Length',5e-3, 'GroundPlaneWidth',10e-3, ...
            'Substrate',d, 'Conductor',metal('Copper'));
        m.Conductor.Thickness = x.em.t;
        C.z0(k) = real(getZ0(m));
    end
    save(cache, '-struct', 'C');
end
if ~isfield(C, 'line'), C.line = em_line_z0(x);  C.line = rmfield(C.line, 'pcb');  save(cache, '-struct', 'C'); end
if ~isfield(C, 'fsync')
    C.fsync = em_net(board, x, 'FSYNC', {'U3','4'}, {'R11','1';'R12','1';'R13','1';'R14','1'}, [50 100 150 200 300]*1e6, 4e-3);
    C.fsync = rmfield(C.fsync, 'pcb');  save(cache, '-struct', 'C');
end
ipc = @(w, h, tt, er) 87/sqrt(er + 1.41)*log(5.98*h/(0.8*w + tt));   % IPC-2141
z46 = table({'0.25 mm';'0.50 mm'}, ...
    [microstrip(0.25,1.51,0.035,x.em.er); microstrip(0.5,1.51,0.035,x.em.er)], ...
    [microstrip(0.25,1.51,1e-4,x.em.er); microstrip(0.5,1.51,1e-4,x.em.er)], ...
    [ipc(0.25,1.51,0.035,x.em.er); ipc(0.5,1.51,0.035,x.em.er)], C.z0.', ...
    'VariableNames', {'width','HJ_t35um_M4','HJ_t0','IPC2141','MoM_getZ0'});
disp(z46);  writetable(z46, fullfile(rep, 'm6_em_z0.csv'));
[~, ~, tpd4] = microstrip(0.25, 1.51, 0.035, x.em.er);
F = C.fsync;
prt = [F.ports];
nm = {'R11';'R12';'R13';'R14'};
em = squeeze(F.S.Parameters(2:5,1,:));
cmp = zeros(4, 3);  zc = [128 154];
for k = 1:2
    St = tl_tree_sparams(board, 'FSYNC', prt, F.f, zc(k), tpd4);
    md = squeeze(St(2:5,1,:));
    cmp(:,k) = rms(abs(em) - abs(md), 2);
    if k == 1, ph128 = rms(rad2deg(angle(em./md)), 2); mdl128 = md; end
end
em46 = table(nm, F.pathLen.', abs(em(:,1)), abs(mdl128(:,1)), cmp(:,1), ph128, cmp(:,2), ...
    'VariableNames', {'load','path_mm','MoM_S_50MHz','M4model_S_50MHz','magErr_Z128','phaseErr_deg_Z128','magErr_Z154'});
disp(em46);  writetable(em46, fullfile(rep, 'm6_em_fsync.csv'));
fprintf('M6  MoM straight line: %.2f ps/mm (M4 %.2f)\n', mean(C.line.tpd_ps_mm(1:3)), tpd4);

%% FR-1.8 plate FEM
massTotal = 0.1101;
S2f = fullfile(p.dir.M2, 'reports', 'm2_results.mat');
if isfile(S2f), S2 = load(S2f); massTotal = S2.res.mass; end
Fc = board_fem(board, x, massTotal, 6e-3);            % coarse, for convergence
Fm = board_fem(board, x, massTotal, 4e-3);
fem = table((1:6).', Fc.fn(1:6), Fm.fn(1:6), 'VariableNames', {'mode','fn_Hmax6mm_Hz','fn_Hmax4mm_Hz'});
disp(fem);  writetable(fem, fullfile(rep, 'm6_fem_modes.csv'));
fprintf('M6  %g g normal to the board: max deflection %.1f um, max von Mises %.2f MPa\n', x.fem.nG, Fm.uzMax*1e6, Fm.vmMax/1e6);

save(fullfile(rep, 'm6_results.mat'), 'q37', 'z46', 'em46', 'fem', 'C');
res.fem = rmfield(Fm, {'mdl','modal','static'});  res.femCoarse = Fc.fn;  res.Q = Q;
save(fullfile(rep, 'm6_results.mat'), 'res', '-append');
m6_figures(Q, x, Fm, F, tpd4, rep, board);
fprintf('M6  done\n');
