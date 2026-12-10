addpath('BADA_3.14','kgbx-lib','matlab_utilities/');

aircraft = 'B738';
ac = LoadAircraftBADA(['BADA_3.14/bada_314_96b6f733f5b65f32a5e7/', aircraft, '__.OPF']);

Vmrc_mach = 0.73; % [-]
Vmrc_IAS = 244.8; % [kts]
h_cruise = 34982; % [ft]

hcross = CrossOverAltitude(Vmrc_IAS,Vmrc_mach,h_cruise);
fprintf("Crossover altitude: %g ft.\n",hcross);
