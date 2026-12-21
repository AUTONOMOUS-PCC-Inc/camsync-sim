function m5_figures(t, ph0, phP, phN, mc, S, E, rep)
%M5_FIGURES  Report figures for M5.
lt = @(f) light_fig(f);
% 1 timer
f = figure('Visible','off', 'Position',[0 0 1100 420]);  lt(f);
subplot(1,2,1); histogram((ph0.interval - t.esp.Tfsync)*1e6, 40, 'FaceColor',[0.06 0.42 0.30]);
xlabel('FSYNC interval - 100 ms [\mus]'); ylabel('count'); title('ISR jitter (\pm1 \mus model)'); grid on
subplot(1,2,2); tm = ph0.fsync/60;
plot(tm, phP.drift*1e3, tm, phN.drift*1e3, tm, ph0.drift*1e3, 'LineWidth',1.4); grid on
xlabel('time [min]'); ylabel('ESP32 time - true time [ms]');
legend(sprintf('+%g ppm',t.esp.clkPpm), sprintf('-%g ppm',t.esp.clkPpm), '0 ppm', 'Location','northwest');
title('Crystal drift (FSYNC and PPS drift together)');
set(findall(f,'Type','axes'),'Color','w');
exportgraphics(f, fullfile(rep,'m5_timer.png'), 'Resolution',150);  close(f);
% 2 skew
f = figure('Visible','off', 'Position',[0 0 1100 420]);  lt(f);
subplot(1,2,1); histogram(mc.boardOn*1e9, 50, 'FaceColor',[0.06 0.42 0.30]); grid on
xlabel('board skew, rising [ns]'); ylabel('runs'); title(sprintf('Board only: p99.7 = %.0f ns', prctile(mc.boardOn,99.7)*1e9));
subplot(1,2,2); histogram(mc.sysRaw*1e6, 60, 'FaceColor',[0.78 0.45 0.17]); hold on
histogram(mc.sysCal*1e6, 60, 'FaceColor',[0.18 0.36 0.54]); grid on
xline(t.mc.skewTarget*1e6, '--k', '10 \mus');
xlabel('exposure skew [\mus]'); ylabel('frames'); legend('raw','per-camera latency removed','Location','north');
title('System incl. cameras');
set(findall(f,'Type','axes'),'Color','w');
exportgraphics(f, fullfile(rep,'m5_skew.png'), 'Resolution',150);  close(f);
% 3 Line1 RC
f = figure('Visible','off', 'Position',[0 0 1100 420]);  lt(f);
t0 = S.tOn;  t1 = S.tOff;
subplot(1,2,1); plot((S.t - t0)*1e6, S.v, 'LineWidth',1.5); grid on; xlim([-2 8]);
yline(t.esp.VIL,'--','VIL'); xlabel('time from opto ON [\mus]'); ylabel('CAM\_Lx [V]'); title('Opto on: fast fall');
subplot(1,2,2); plot((S.t - t1)*1e6, S.v, 'LineWidth',1.5); grid on; xlim([-20 250]);
yline(t.esp.VIH,'--','VIH'); xlabel('time from opto OFF [\mus]'); ylabel('CAM\_Lx [V]'); title('Opto off: slow rise via 4.7 k');
set(findall(f,'Type','axes'),'Color','w');
exportgraphics(f, fullfile(rep,'m5_line1_rc.png'), 'Resolution',150);  close(f);
% 4 Simulink timeline
f = figure('Visible','off', 'Position',[0 0 1100 520]);  lt(f);
ord = [1 10 12 6 7 8 9];  lab = {'FSYNC','PPS','GPRMC TX','EXP CAM1','EXP CAM2','EXP CAM3','EXP CAM4'};
hold on
for k = 1:numel(ord)
    y0 = numel(ord) - k;
    stairs(E.t*1e3, y0 + 0.7*E.x(:,ord(k)), 'LineWidth',1.3);
end
set(gca,'YTick',0:numel(ord)-1,'YTickLabel',fliplr(lab)); xlim([0 250]); grid on
xlabel('time [ms]'); title('Simulink nominal model: one PPS second (first 250 ms)');
set(findall(f,'Type','axes'),'Color','w');
exportgraphics(f, fullfile(rep,'m5_timeline.png'), 'Resolution',150);  close(f);
end

function light_fig(f)
try, theme(f, 'light'); catch, end
set(f, 'Color','w');
end
