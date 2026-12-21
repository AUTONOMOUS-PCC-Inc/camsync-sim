%RUN_ALL  Rebuild everything from the Gerber folder set in data/params_board.m.
%   Milestone order (PRD v0.4, section 8): M1 -> M2, M3, M4 -> M5 (-> M6).
%   Each milestone folder Mx_* holds its code, tests/ and reports/.
%   A milestone runs if it has a run_mX.m script; otherwise it is skipped.
root = fileparts(mfilename('fullpath'));
% Simulink cache (.slxc) and build files (slprj) go to cache/, not the project root
Simulink.fileGenControl('set', 'CacheFolder', fullfile(root, 'cache'), ...
    'CodeGenFolder', fullfile(root, 'cache'), 'createDir', true);
addpath(fullfile(root, 'data'));
p = params_board();
ms = fieldnames(p.dir);
for k = 1:numel(ms), addpath(p.dir.(ms{k})); end

for k = 1:numel(ms)
    f = fullfile(p.dir.(ms{k}), ['run_' lower(ms{k}) '.m']);
    if exist(f, 'file')
        fprintf('==== %s ====\n', ms{k}); run(f);
    else
        fprintf('==== %s  (not built yet)\n', ms{k});
    end
end
