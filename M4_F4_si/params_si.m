function s = params_si()
%PARAMS_SI  Inputs for M4 (F4 electrical). [doc] document, [ds] datasheet, [est] estimate, [meas] measured
s.er      = 4.4;          % FR-4 relative permittivity [est] (4.3-4.5 range checked)
s.erRange = [4.3 4.5];
s.h       = 1.51;         % mm dielectric between copper layers [doc] gbrjob/fab_spec (1.6 board)
s.t       = 0.035;        % mm copper, 1 oz [doc]
s.rho     = 1.72e-8;      % ohm m copper at 20 C
s.alpha   = 0.00393;      % 1/K copper tempco
s.T       = 40;           % C board temperature inside the cyberdeck [est]
s.segMax  = 5;            % mm lumped segment length for the line models

% drivers
s.esp.Rout = 30;          % ohm ESP32-S3 GPIO output resistance, default drive [est]
s.esp.tr   = 2e-9;        % s 10-90 % edge [est]; also run with 5 ns
s.esp.trSweep = [1 2 5] * 1e-9;
s.esp.Cpin = 3e-12;       % F
s.esp.Voh  = 3.3;         % V

% loads
s.padC     = 1e-12;       % F pad + via stub at each load [est]
s.fsync.R  = 1000;        % ohm R11-R14 [doc] BOM
s.fsync.Cbe = 25e-12;     % F 2N2222A input capacitance (Cibo max) [ds]
s.fsync.Vf = 0.7; s.fsync.Ron = 10;   % base-emitter as a diode [est]
s.cmosC    = 5e-12;       % F 74AHCT125 / MAX3232 logic input [est]

% supply loads for IR drop (A), [est] unless noted
s.vbus = 4.78;            % V measured at the board [meas] SEM 2026-09-29
s.load5V = {'R31', '1', 10e-3; 'R32', '1', 10e-3; 'R33', '1', 10e-3; 'R34', '1', 10e-3; ...   % camera Line0 7-10 mA [doc SEM 08-25]
            'U1', '14', 5e-3; 'U2', '16', 10e-3};
s.src5V  = {'U3', '21'};
s.load3V3 = {'R41', '1', 0.7e-3; 'R42', '1', 0.7e-3; 'R43', '1', 0.7e-3; 'R44', '1', 0.7e-3};
s.src3V3 = {'U3', '1'; 'U3', '2'};
s.maxDropPct = 2;         % % criterion (PRD FR-4.2)
s.maxOvershootPct = 10;   % % criterion (PRD FR-4.3 acceptance)
end
