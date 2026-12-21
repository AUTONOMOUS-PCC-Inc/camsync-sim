function R = ir_drop(board, s, net, src, loads)
%IR_DROP  FR-4.2 DC voltage drop along one supply net (resistive network from the Gerber tracks).
%   src   {ref pin; ...} pads held at the source voltage, loads {ref pin current_A; ...}
%   R.node table, R.loads table (drop per load), R.maxDrop [V], R.totalI [A]
G = net_graph(board, net);
rhoT = s.rho * (1 + s.alpha * (s.T - 20));
n = size(G.xy, 1);
gE = (G.E(:,4) * 1e-3 * s.t * 1e-3) ./ (rhoT * max(G.E(:,3), 1e-3) * 1e-3);    % S
Y = sparse([G.E(:,1); G.E(:,2); G.E(:,1); G.E(:,2)], [G.E(:,2); G.E(:,1); G.E(:,1); G.E(:,2)], [-gE; -gE; gE; gE], n, n);
% vias join layers: nodes share xy already (merged); pads may sit on several nodes -> tie them
I = zeros(n, 1);
srcNodes = arrayfun(@(k) G.pad.node(strcmp(G.pad.ref, src{k,1}) & strcmp(G.pad.pin, src{k,2})), 1:size(src, 1));
ld = zeros(size(loads, 1), 1);
for k = 1:size(loads, 1)
    ld(k) = G.pad.node(strcmp(G.pad.ref, loads{k,1}) & strcmp(G.pad.pin, loads{k,2}));
    I(ld(k)) = I(ld(k)) - loads{k,3};
end
fix = unique(srcNodes); free = setdiff(1:n, fix);
% isolated nodes (pads without tracks) get a tiny conductance to keep Y regular
Y = Y + speye(n) * 1e-12;
dV = zeros(n, 1);                                                    % drop relative to the source
dV(free) = -(Y(free, free) \ I(free));
R.node = table(G.xy(:,1), G.xy(:,2), dV, 'VariableNames', {'x', 'y', 'drop_V'});
R.loads = table(loads(:,1), loads(:,2), cell2mat(loads(:,3)), dV(ld), 'VariableNames', {'ref', 'pin', 'I_A', 'drop_V'});
R.maxDrop = max(dV(ld)); R.totalI = sum(cell2mat(loads(:,3)));
R.graph = G;
end
