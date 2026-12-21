function R = em_line_z0(x, w, L, f, maxEdge)
%EM_LINE_Z0  FR-4.6 check of the M4 microstrip formula with a MoM model.
%  A straight trace (width w, length L, metres) over a full ground plane,
%  ports at both ends. Z0 and per-mm delay come from the ABCD matrix.
if nargin < 2, w = 0.25e-3; end
if nargin < 3, L = 40e-3; end
if nargin < 4, f = [50e6 100e6 200e6 400e6 700e6 1e9]; end
if nargin < 5, maxEdge = 2e-3; end
gw = 20e-3;  gl = L + 10e-3;
tr  = traceRectangular('Length', L, 'Width', w, 'Center', [0 0]);
gnd = traceRectangular('Length', gl, 'Width', gw, 'Center', [0 0]);
d = dielectric('Name','FR4', 'EpsilonR', x.em.er, 'LossTangent', x.em.tand, 'Thickness', x.em.h);
pcb = pcbComponent('Name','line', 'BoardShape', gnd, 'BoardThickness', x.em.h, ...
    'Layers', {tr, d, gnd}, 'FeedLocations', [-L/2 0 1 3; L/2 0 1 3], 'FeedDiameter', w);
mesh(pcb, 'MaxEdgeLength', maxEdge);
S = sparameters(pcb, f);
A = abcdparameters(S);
Ap = A.Parameters;
B = squeeze(Ap(1,2,:));  C = squeeze(Ap(2,1,:));  Aa = squeeze(Ap(1,1,:));
R.f = f(:);
R.Z0 = real(sqrt(B./C));
gl_ = acosh(Aa);                                   % gamma * L
R.tpd_ps_mm = abs(imag(gl_)) ./ (2*pi*R.f) / (L*1e3) * 1e12;
R.eeff = (R.tpd_ps_mm*1e-12*1e3*299792458).^2;
R.pcb = pcb;  R.L = L;  R.maxEdge = maxEdge;  R.A = Ap;
end
