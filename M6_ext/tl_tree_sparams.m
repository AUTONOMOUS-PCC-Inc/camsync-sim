function S = tl_tree_sparams(board, net, ports, f, Z0, tpd, zref)
%TL_TREE_SPARAMS  S-parameters of a net modelled as lossless transmission-line
%  segments (the M4 picture): every track segment is a line of impedance Z0
%  and delay tpd (ps/mm). ports = {ref pin; ...}, first is the source.
%  Used to compare the MoM result of FR-4.6 with the M4 line model.
if nargin < 7, zref = 50; end
G = net_graph(board, net);
N = size(G.xy, 1);
pn = zeros(size(ports, 1), 1);
for k = 1:size(ports, 1)
    pn(k) = G.pad.node(strcmp(G.pad.ref, ports{k,1}) & strcmp(G.pad.pin, ports{k,2}));
end
in = setdiff(1:N, pn);
S = zeros(numel(pn), numel(pn), numel(f));
for fi = 1:numel(f)
    Y = zeros(N);
    for e = 1:size(G.E, 1)
        i = G.E(e,1);  j = G.E(e,2);  L = G.E(e,3);
        if i == j || L <= 0, continue; end
        th = 2*pi*f(fi)*tpd*1e-12*L;                   % electrical length [rad]
        y11 = -1i*cot(th)/Z0;  y12 = 1i/(Z0*sin(th));
        Y(i,i) = Y(i,i) + y11;  Y(j,j) = Y(j,j) + y11;
        Y(i,j) = Y(i,j) + y12;  Y(j,i) = Y(j,i) + y12;
    end
    Yp = Y(pn,pn) - Y(pn,in) / Y(in,in) * Y(in,pn);
    I = eye(numel(pn));
    S(:,:,fi) = (I - zref*Yp) / (I + zref*Yp);
end
end
