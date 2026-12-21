function [d, overlap] = poly_distance(A, B)
%POLY_DISTANCE  Minimum edge-to-edge distance between two closed polygons (Nx2, first = last row).
%   overlap = true when one polygon reaches into the other (then d = 0).
inA = any(inpolygon(B(:,1), B(:,2), A(:,1), A(:,2)));
inB = any(inpolygon(A(:,1), A(:,2), B(:,1), B(:,2)));
overlap = inA || inB;
if overlap, d = 0; return; end
d = min(pts2edges(A, B), pts2edges(B, A));
end

function d = pts2edges(P, Q)
% distance from points P to the edges of polygon Q, only edges near P's bounding box
a = Q(1:end-1, :); b = Q(2:end, :);
lo = min(P) - 2; hi = max(P) + 2;
keep = ~(max(a(:,1), b(:,1)) < lo(1) | min(a(:,1), b(:,1)) > hi(1) | max(a(:,2), b(:,2)) < lo(2) | min(a(:,2), b(:,2)) > hi(2));
if ~any(keep), d = inf; return; end
a = a(keep, :); b = b(keep, :);
ab = b - a; L2 = sum(ab.^2, 2); L2(L2 == 0) = eps;
px = P(:, 1); py = P(:, 2);
t = ((px - a(:,1)') .* ab(:,1)' + (py - a(:,2)') .* ab(:,2)') ./ L2';
t = min(max(t, 0), 1);
cx = a(:,1)' + t .* ab(:,1)'; cy = a(:,2)' + t .* ab(:,2)';
d = sqrt(min((px - cx).^2 + (py - cy).^2, [], 'all'));
end
