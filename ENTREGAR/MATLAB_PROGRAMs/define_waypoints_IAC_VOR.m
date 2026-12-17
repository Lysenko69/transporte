%% IAC LEPA - VOR RWY 06L
clear; clc;
NM2m = 1852;   % metros por milla nautica

%% 1. Radioayudas de referencia
JOA = wp_fijo('JOA', 'N039°33''53.00"', 'E002°44''48.00"');
CDP = wp_fijo('CDP', 'N039°41''51.70"', 'E003°26''03.70"');

%% 2. Waypoints en orden de ruta
% Aproximacion inicial, intermedia, final y tramo visual
wp_iac(1) = wp_fijo('ANDRAITX (IAF)',   'N039°32''58.00"', 'E002°23''45.10"');
wp_iac(2) = wp_polar('Aux1', JOA, 14.89, 270 - 13.1);                  % Cruce con R-256 JOA
wp_iac(3) = wp_polar('Aux2', JOA, 14.10, 270 - 24.1);                  % Cruce con R-245 JOA
wp_iac(4) = wp_polar('Aux3', JOA, 13.70, 270 - 27.3);                  % Viraje hacia R-237 JOA
wp_iac(5) = wp_polar('Aux4', JOA, 12.88, 270 - 30.8);                  % Viraje hacia R-237 JOA
wp_iac(6) = wp_fijo('IF (11 DME JOA)',  'N039°28''02.20"', 'E002°32''45.10"');
wp_iac(7) = wp_fijo('FAF (6 DME JOA)',  'N039°30''41.90"', 'E002°38''13.70"');
wp_iac(8) = wp_fijo('MAPT (3 DME JOA)', 'N039°32''17.30"', 'E002°41''30.60"');
wp_iac(9) = wp_fijo('LEPA_06L (THR)',   'N039°32''49.75"', 'E002°42''38.65"');

n_thr = 9;   % indice del umbral para referenciar distancias

% Aproximacion frustrada (identica trayectoria desde MAPT/THR)
wp_iac(10) = wp_fijo('JOA (Frustr.)',       'N039°33''53.00"', 'E002°44''48.00"');
wp_iac(11) = wp_polar('JOA_D7.5 (Frustr.)', JOA, 7.5,  26 + 1);        % R-026 JOA
wp_iac(12) = wp_polar('CDP_D20 (Frustr.)',  CDP, 20.0, 268 + 1);       % R-268 CDP

N = numel(wp_iac);

%% 3. Derrotas y distancias
wp_iac(1).dist  = 0;
wp_iac(1).track = 0;
for i = 2:N
    [s, rumbo, ~] = orto_distazi(wp_iac(i-1).lat, wp_iac(i-1).lon, ...
                                 wp_iac(i).lat,   wp_iac(i).lon);
    wp_iac(i).track = mod(rumbo, 360);                    % rumbo del tramo
    wp_iac(i).dist  = s;                                  % distancia del tramo [m]
end

wp_iac(n_thr).Total_dist = 0;                             % distancia respecto al umbral [m]
for i = (n_thr - 1):-1:1
    wp_iac(i).Total_dist = wp_iac(i+1).Total_dist + wp_iac(i+1).dist;
end
for i = (n_thr + 1):N
    wp_iac(i).Total_dist = wp_iac(i-1).Total_dist + wp_iac(i).dist;
end

%% 4. Restricciones de altitud y velocidad
alt_min_vec = [5000, 3600, 2300, 2300, 2300, 2300, 1500, 1080, 67,   1500, 3000, 3000];   % [ft]
alt_max_vec = [6000, 6000, 6000, 6000, 6000, 6000, 1500, 1500, 67,   3000, 3000, 3000];   % [ft]
ias_min_vec = [0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0];      % [kt]
ias_max_vec = [210,  210,  210,  210,  210,  180,  160,  160,  160,  185,  185,  210];    % [kt]

for i = 1:N
    wp_iac(i).alt_min = alt_min_vec(i);
    wp_iac(i).alt_max = alt_max_vec(i);
    wp_iac(i).ias_min = ias_min_vec(i);
    wp_iac(i).ias_max = ias_max_vec(i);
end

%% 5. Salidas
attr_iac = default_attr('ff0000ff', 3, 'IAC_VOR');
kmlwrite_polyline(wp_iac, 'IAC_VOR_RWY_06L.kml', attr_iac);
myxlswrite_SID('LEPA_IAC_VOR_06L', wp_iac);

%% 6. Perfil vertical de la IAC (VOR RWY 06L)
dist_NM = [wp_iac.Total_dist] / NM2m;
dist_NM(n_thr+1:end) = -dist_NM(n_thr+1:end);   % signo negativo tras el umbral (frustrada)
alt_min = [wp_iac.alt_min];
alt_max = [wp_iac.alt_max];
is_aux  = startsWith({wp_iac.name}, 'Aux');

figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 20 10]); hold on;
fill([dist_NM fliplr(dist_NM)], [alt_min fliplr(alt_max)], [0.90 0.94 0.99], 'EdgeColor', 'none', 'DisplayName', 'Envolvente permitida');

plot(dist_NM, alt_max, '--', 'Color', [0.80 0.15 0.15], 'LineWidth', 1.6, 'DisplayName', 'Altitud máxima');
plot(dist_NM, alt_min, '-',  'Color', [0.00 0.32 0.65], 'LineWidth', 1.8, 'DisplayName', 'Altitud mínima / nominal');

scatter(dist_NM(~is_aux), alt_min(~is_aux), 42, [0.00 0.32 0.65], 'filled', 'DisplayName', 'Fijos publicados');
scatter(dist_NM(is_aux),  alt_min(is_aux),  32, 'w', 'filled', 'MarkerEdgeColor', [0.00 0.32 0.65], 'LineWidth', 1.2, 'DisplayName', 'Puntos auxiliares');
xline(0, ':', 'Color', [0.5 0.5 0.5], 'LineWidth', 1.0, 'HandleVisibility', 'off');

for k = 1:N
    fw = 'bold'; col = [0.1 0.1 0.1];
    if is_aux(k), fw = 'normal'; col = [0.45 0.45 0.45]; end
    x_txt = dist_NM(k) + 0.4 * (k == 8) + 1.1 * (k == n_thr);
    y_txt = max(alt_min(k), alt_max(k)) * (k >= 7) + alt_min(k) * (k < 7) + 220;
    text(x_txt, y_txt, wp_iac(k).name, 'Rotation', 65, 'FontSize', 7.5, 'FontWeight', fw, 'Color', col, 'Interpreter', 'none');
end

xlim([min(dist_NM)-2.5, max(dist_NM)+2.2]); ylim([0 8400]); yticks(0:1000:6000);
ax = gca; ax.XDir = 'reverse'; ax.YAxis.Exponent = 0; ax.Box = 'on'; ax.GridAlpha = 0.2; grid on;
xlabel('Distancia respecto al umbral [NM]'); ylabel('Altitud [ft]');
title('Envolvente de operación IAC VOR RWY 06L (LEPA)');
legend('Location', 'northeast', 'FontSize', 12);
exportgraphics(gcf, 'envolvente_vertical_IAC_VOR.png', 'Resolution', 300);
