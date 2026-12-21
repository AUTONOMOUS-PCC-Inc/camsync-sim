function T = e4_predict(t)
%E4_PREDICT  FR-3.8 predictions for P3 experiment E4 (scope on FSYNC and Line1).
%  Two Line1 polarities:
%   A: opto output ON during exposure -> CAM_Lx falls at exposure start (fast)
%   B: opto output ON outside exposure -> CAM_Lx falls at exposure end,
%      rises at exposure start (slow, through R4).
%  The firmware records the FALLING edge.
ton = trigger_path(t);
L = line1_rc(t);
expStart = ton + t.cam.lat;                 % excluding TriggerDelay
A_fall = expStart + t.cam.optoOn + L.tFall;
B_rise = expStart + t.cam.optoOff + L.tRise;
B_fall = expStart + t.cam.expo + t.cam.optoOn + L.tFall;
T = table(t.cams.', t.cam.TD.'*1e3, ton.'*1e9, t.cam.lat.'*1e6, A_fall.'*1e6, B_rise.'*1e6, B_fall.'*1e3, ...
    repmat(L.tFall*1e6,4,1), repmat(L.tRise*1e6,4,1), ...
    'VariableNames', {'camera','TriggerDelay_ms','Line0_on_ns','cam_latency_us', ...
    'A_recordedFall_us','B_startRise_us','B_recordedFall_ms','node_fall_us','node_rise_us'});
end
