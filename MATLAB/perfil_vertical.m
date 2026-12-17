%% EXTRACT_BADA.M  Load BADA data for the chosen aircraft and print it
clear; clc;
addpath('BADA_3.14','kgbx-lib/bada','matlab_utilities');

bada_dir = 'BADA_3.14/bada_314_96b6f733f5b65f32a5e7/';
aircraft = 'B738';                              % 737 MAX 8

ac = LoadAircraftBADA([bada_dir aircraft '__.OPF']);
% Crossover altitude (Vmo/Mmo, as in the brief) and with Eurocontrol speeds
hcross     = CrossOverAltitude(280, 0.73, 35000);
fprintf('\nhmax = %g ft\n', ac.envelope.hmax);
fprintf('Crossover (Vmo/Mmo)   : %g ft\n', hcross);
