function G = gprmc_check(t)
%GPRMC_CHECK  FR-3.5 NMEA $GPRMC timing against the PPS edge at J5.
bitT  = 1/t.nmea.baud;
dur   = t.nmea.bytes * t.nmea.bits * bitT;
ppsJ5 = t.esp.pinSkew + t.pps.tpd(2);                 % PPS at J5 vs FSYNC tick
start = t.nmea.start + t.nmea.txDelay;                % vs PPS GPIO
done  = start + dur;
div   = t.nmea.uartClk / t.nmea.baud;                 % ESP32 UART: integer + n/16
divQ  = floor(div) + round((div - floor(div))*16)/16;
baudErrPpm = (div/divQ - 1)*1e6;
totErrPpm  = abs(baudErrPpm) + t.esp.clkPpm;
% UART receiver tolerance: last stop bit sampled mid-bit -> 0.5 bit over 9.5 bits
uartTolPct = 0.5/9.5*100/2;                           % split between both ends
G.dur = dur;  G.start = start;  G.done = done;  G.ppsJ5 = ppsJ5;
G.baudErrPpm = baudErrPpm;  G.totErrPpm = totErrPpm;
G.table = table( ...
    {'문장 길이';'송신 시작 (PPS 후)';'송신 끝 (PPS 후)';'보율 오차 (분주 + 수정)';'PPS 핀 → J5 (74AHCT125 최대)'}, ...
    {sprintf('%d B × %d bit / %d bps',t.nmea.bytes,t.nmea.bits,t.nmea.baud); '노트 권장'; sprintf('≤ %.0f ms',t.nmea.doneMax*1e3); sprintf('< %.1f %% (UART 허용)',uartTolPct); '참고'}, ...
    [dur*1e3; start*1e3; done*1e3; totErrPpm; ppsJ5*1e9], ...
    {'ms';'ms';'ms';'ppm';'ns'}, ...
    [true; start <= t.nmea.startMax; done <= t.nmea.doneMax; totErrPpm*1e-4 < uartTolPct; true], ...
    'VariableNames', {'item','criterion','value','unit','pass'});
G.pass = all(G.table.pass);
end
