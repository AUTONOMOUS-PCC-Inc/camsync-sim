function [Z0, eeff, tpd] = microstrip(w, h, t, er)
%MICROSTRIP  Hammerstad-Jensen microstrip with thickness correction.
%   w, h, t in mm. Returns Z0 [ohm], effective permittivity, delay tpd [ps/mm].
we = w + t / pi * (1 + log(2 * h ./ t));           % effective width for finite thickness (w/h < 1/(2pi) form not needed here)
u = we ./ h;
a = 1 + 1/49 * log((u.^4 + (u/52).^2) ./ (u.^4 + 0.432)) + 1/18.7 * log(1 + (u/18.1).^3);
b = 0.564 * ((er - 0.9) ./ (er + 3)).^0.053;
eeff = (er + 1)/2 + (er - 1)/2 * (1 + 10 ./ u).^(-a .* b);
f = 6 + (2*pi - 6) * exp(-(30.666 ./ u).^0.7528);
Z0 = 60 ./ sqrt(eeff) .* log(f ./ u + sqrt(1 + (2 ./ u).^2));
tpd = sqrt(eeff) / 299.792458 * 1e3;              % ps/mm
end
