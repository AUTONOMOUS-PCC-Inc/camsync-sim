function m6_figures(Q, x, Fm, F, tpd4, rep, board)
%M6_FIGURES  Report figures for M6.
% 1 trigger waveforms
f = figure('Visible','off', 'Position',[0 0 1100 420]);  light(f);
subplot(1,2,1); hold on
for k = 1:numel(Q), plot((Q{k}.t - Q{k}.t0)*1e9, Q{k}.ic*1e3, 'LineWidth',1.4); end
xlim([-20 120]); grid on; xlabel('time from FSYNC edge [ns]'); ylabel('LED current [mA]');
legend(compose('R_{int} %.0f \\Omega', x.cam.Rint), 'Location','east'); title('Turn-on (2N2222A SPICE)');
subplot(1,2,2); hold on
for k = 1:numel(Q)
    tf = Q{k}.t0 + 1.5*x.drv.tr + x.drv.high;
    plot((Q{k}.t - tf)*1e9, Q{k}.ic*1e3, 'LineWidth',1.4);
end
xlim([-50 700]); grid on; xlabel('time from FSYNC falling edge [ns]'); ylabel('LED current [mA]'); title('Turn-off: storage time');
set(findall(f,'Type','axes'),'Color','w');
exportgraphics(f, fullfile(rep,'m6_trigger_spice.png'), 'Resolution',150);  close(f);
% 2 FEM first mode
f = figure('Visible','off', 'Position',[0 0 1100 460]);  light(f);
for k = 1:2
    subplot(1,2,k);
    pdeplot3D(Fm.modal.Mesh, ColorMapData = Fm.modal.ModeShapes.uz(:,k));
    view(30, 35); title(sprintf('Mode %d: %.0f Hz', k, Fm.fn(k))); colorbar off
end
exportgraphics(f, fullfile(rep,'m6_fem_modes.png'), 'Resolution',150);  close(f);
% 3 EM vs M4 line model
f = figure('Visible','off', 'Position',[0 0 760 440]);  light(f);
fm = linspace(F.f(1), F.f(end), 60);
St = tl_tree_sparams(board, 'FSYNC', F.ports, fm, 128, tpd4);
co = lines(4);  hold on
for k = 1:4
    plot(fm/1e6, squeeze(abs(St(k+1,1,:))), '-', 'Color',co(k,:), 'LineWidth',1.3);
    plot(F.f/1e6, squeeze(abs(F.S.Parameters(k+1,1,:))), 'o', 'Color',co(k,:), 'MarkerFaceColor',co(k,:));
end
grid on; xlabel('frequency [MHz]'); ylabel('|S_{k1}|  (50 \Omega ports)');
legend({'R11 line model','R11 MoM','R12 line model','R12 MoM','R13 line model','R13 MoM','R14 line model','R14 MoM'}, 'Location','eastoutside');
title('FSYNC: RF PCB MoM (dots) vs M4 line model, Z_0 128 \Omega (lines)');
set(findall(f,'Type','axes'),'Color','w');
exportgraphics(f, fullfile(rep,'m6_em_fsync.png'), 'Resolution',150);  close(f);
end

function light(f)
try, theme(f, 'light'); catch, end
set(f, 'Color','w');
end
