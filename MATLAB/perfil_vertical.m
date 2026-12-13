%% EXTRACT_BADA.M  Load BADA data for the chosen aircraft and print it
clear; clc;
addpath('BADA_3.14','kgbx-lib/bada','matlab_utilities');

bada_dir = 'BADA_3.14/bada_314_96b6f733f5b65f32a5e7/';
aircraft = 'B738';                              % 737 MAX 8

ac = LoadAircraftBADA([bada_dir aircraft '__.OPF']);
show(ac, 'ac');

% Crossover altitude (Vmo/Mmo, as in the brief) and with Eurocontrol speeds
hcross     = CrossOverAltitude(ac.envelope.Vmo, ac.envelope.Mmo, ac.envelope.hmax);
fprintf('\nhmax = %g ft\n', ac.envelope.hmax);
fprintf('Crossover (Vmo/Mmo)   : %g ft\n', hcross);

save(['bada_' aircraft '.mat'], 'ac');

function show(s, name)
    for f = fieldnames(s)'
        v = s.(f{1});  n = [name '.' f{1}];
        if isstruct(v),            show(v, n);
        elseif isnumeric(v)        fprintf('%-28s = %s\n', n, mat2str(v));
        else                       fprintf('%-28s = %s\n', n, char(v));
        end
    end
end

V2_IAS = 145; %[kts] Extracted from EuroControl