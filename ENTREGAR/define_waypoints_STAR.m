%% STAR LEPA - LORES4M
% Ejecutar tras define_waypoints_IAC_ILS_Z para heredar wp_iac(1).Total_dist
if ~exist('wp_iac', 'var')
    define_waypoints_IAC_ILS_Z;
end
    addpath('C:/Users/RAFA/Documents/GitHub/transporte/MATLAB/matlab_utilities/kgbx-lib/kml','C:/Users/RAFA/Documents/GitHub/transporte/MATLAB/matlab_utilities/kgbx-lib/geo','C:/Users/RAFA/Documents/GitHub/transporte/MATLAB/matlab_utilities');
NM2m = 1852;   % metros por milla nautica
clear wp_star

%% 1. Waypoints en orden de ruta
% Fijos publicados
wp_star(1) = wp_fijo('LORES',    'N040°30''00.00"', 'E002°42''09.00"');   % Inicio de la STAR
wp_star(2) = wp_fijo('POSBA',    'N040°13''11.00"', 'E002°54''19.00"');
wp_star(3) = wp_fijo('NUDSA',    'N040°02''53.00"', 'E003°01''44.00"');   % SLP (MAX IAS 250 kt)
wp_star(4) = wp_fijo('XOTNU',    'N039°50''00.00"', 'E002°56''01.00"');
wp_star(5) = wp_fijo('TAKUS',    'N039°46''28.00"', 'E002°49''17.00"');   % SLP (MAX IAS 230 kt)
wp_star(6) = wp_fijo('EVOLI',    'N039°42''56.00"', 'E002°42''35.00"');

% Punto auxiliar (4.0 NM antes de ADX) y fijo final
ADX_ref = wp_fijo('ANDRAITX', 'N039°32''58.00"', 'E002°23''45.10"');
[~, az_ev_adx, ~] = loxo_distazi(wp_star(6).lat, wp_star(6).lon, ADX_ref.lat, ADX_ref.lon);
wp_star(7) = wp_polar('37_DME_POS', ADX_ref, 4.0, mod(az_ev_adx + 180, 360));
wp_star(8) = ADX_ref;                                                     % IAF NDB ADX

N = numel(wp_star);

%% 2. Derrotas y distancias
wp_star(1).dist  = 0;
wp_star(1).track = 0;
for i = 2:N
    [s, rumbo, ~] = orto_distazi(wp_star(i-1).lat, wp_star(i-1).lon, ...
                                 wp_star(i).lat,   wp_star(i).lon);
    wp_star(i).track = mod(rumbo, 360);   % rumbo del tramo
    wp_star(i).dist  = s;                 % distancia del tramo [m]
end

% Distancia restante hasta el umbral LEPA_06L [m]
wp_star(N).Total_dist = wp_iac(1).Total_dist;
for i = (N - 1):-1:1
    wp_star(i).Total_dist = wp_star(i+1).Total_dist + wp_star(i+1).dist;
end

%% 3. Restricciones de altitud y velocidad
alt_min_vec = [7000,  7000,  7000,  7000,  7000,  5500,  5000,  5000];   % [ft]
alt_max_vec = [40000, 40000, 40000, 40000, 40000, 40000, 40000, 40000];   % [ft]
ias_min_vec = [0,     0,     0,     0,     0,     0,     0,     0];       % [kt]
ias_max_vec = [350,   250,   250,   250,   230,   230,   230,   210];     % [kt]

for i = 1:N
    wp_star(i).alt_min = alt_min_vec(i);
    wp_star(i).alt_max = alt_max_vec(i);
    wp_star(i).ias_min = ias_min_vec(i);
    wp_star(i).ias_max = ias_max_vec(i);
end

%% 4. Salidas
attr_star = default_attr('ff0000ff', 3, 'STAR_LORES4M');
%kmlwrite_polyline(wp_star, 'STAR_LORES4M.kml', attr_star);
%myxlswrite_SID('LEPA_STAR_LORES4M', wp_star);

%% 5. Perfil vertical de la STAR (LORES4M)
dist_NM = [wp_star.Total_dist] / NM2m;
alt_min = [wp_star.alt_min];
alt_max = [wp_star.alt_max];
is_aux  = strcmp({wp_star.name}, '37_DME_POS');

figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 20 10]); hold on;
fill([dist_NM fliplr(dist_NM)], [alt_min fliplr(alt_max)], [0.90 0.94 0.99], ...
    'EdgeColor', 'none', 'DisplayName', 'Envolvente permitida');

plot(dist_NM, alt_max, '--', 'Color', [0.80 0.15 0.15], 'LineWidth', 1.6, ...
    'DisplayName', 'Altitud máxima (40000 ft)');
plot(dist_NM, alt_min, '-',  'Color', [0.00 0.32 0.65], 'LineWidth', 1.8, ...
    'DisplayName', 'Altitud mínima publicada');

scatter(dist_NM(~is_aux), alt_min(~is_aux), 42, [0.00 0.32 0.65], 'filled', ...
    'DisplayName', 'Fijos publicados');
scatter(dist_NM(is_aux),  alt_min(is_aux),  32, 'w', 'filled', ...
    'MarkerEdgeColor', [0.00 0.32 0.65], 'LineWidth', 1.2, 'DisplayName', 'Punto auxiliar');

for k = 1:N
    fw = 'bold'; col = [0.1 0.1 0.1];
    if is_aux(k), fw = 'normal'; col = [0.45 0.45 0.45]; end
    text(dist_NM(k), alt_min(k) + 1200, wp_star(k).name, 'Rotation', 65, ...
        'FontSize', 7.5, 'FontWeight', fw, 'Color', col, 'Interpreter', 'none');
end

xlim([min(dist_NM)-3, max(dist_NM)+3]);
ylim([0 44000]); yticks(0:5000:40000);
ax = gca;
ax.XDir = 'reverse';
ax.YAxis.Exponent = 0;
ax.Box = 'on';
ax.GridAlpha = 0.2;
grid on;

xlabel('Distancia restante hasta el umbral [NM]');
ylabel('Altitud [ft]');
title('Envolvente de operación STAR LORES4M (LEPA)');
legend('Position', [0.56 0.50 0.33 0.26], 'FontSize', 12);
exportgraphics(gcf, 'perfil_vertical_STAR.png', 'Resolution', 300);
