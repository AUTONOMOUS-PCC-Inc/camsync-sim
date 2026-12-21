function [fn, V] = mount_modes(board, q)
%MOUNT_MODES  Rigid-board modes on four stand-off springs (analytic check of the Simscape model).
%   fn [Hz] six natural frequencies, V mode shapes [dx dy dz rx ry rz].
A = board_assembly(board, q); G = deck_geometry(board, q);
m = A.mass; I = A.inertia; c = A.com;                  % kg, kg m^2, m
K = zeros(6);
kt = diag([q.mount.kLat q.mount.kLat q.mount.kAxial]);
for k = 1:size(G.holes, 1)
    r = [G.holes(k, :) q.place.standoff] * 1e-3 - c;   % spring attachment relative to COM
    S = [0 -r(3) r(2); r(3) 0 -r(1); -r(2) r(1) 0];
    T = [eye(3), -S];                                  % point displacement = u + theta x r
    K = K + T' * kt * T + blkdiag(zeros(3), q.mount.kRot * eye(3));
end
M = blkdiag(m * eye(3), I);
[V, D] = eig(K, M);
[w2, i] = sort(diag(D)); V = V(:, i);
fn = sqrt(max(w2, 0)) / (2*pi);
end
