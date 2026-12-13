%% SID_TEST2.M  Perfil vertical de ascenso EGCC 23R (SID SANBA 1R) hasta el TOC
% Perfil vertical del ascenso calculado con el modelo BADA 3.14 del B738
% (balance de energía). Las restricciones de la SID (fijos, altitudes mínima y
% máxima) se leen de la tabla Excel generada en la fase de salida (sección 4).
%
% Tramos del ascenso (SPD = velocidad constante, PTH = trayectoria geométrica):
%   C1   SPD  CAS = V2+20     Tr = 1      desde la pista hasta 800 ft AAL
%   C2   SPD  CAS = V2+20     Tr = 0.8    hasta 3000 ft AAL (altura de aceleración)
%   C31  PTH  ROC = ROC_C31   Tr = 0.8    acelera a 250 kt ascendiendo hasta 5000 ft
%   C32  PTH  horizontal (ROC = 0) Tr = 0.8    acelera a 250 kt hasta SANBA (5000 ft)
%   C41  SPD  CAS = 250       ROC = ROC_C41   hasta FL100
%   C42  PTH  horizontal (ROC = 0) Tr = 0.8    acelera a 290 kt IAS en FL100
%   C43  SPD  CAS = 290       ROC = ROC_C43   hasta la altitud de cruce
%   C5   SPD  Mach = M_econ   ROC = ROC_C5    hasta la altitud de crucero (TOC)
%
% Funciones necesarias: Constants, LoadAircraftBADA, CrossOverAltitude, getAtmosphericData, cas2tas, tas2cas

clear; clc; close all;
run Constants;

%% 1. DATOS DE ENTRADA
ac = LoadAircraftBADA('BADA_3.14/bada_314_96b6f733f5b65f32a5e7/B738__.OPF');

V2       = 145;                  % [kt]
CAS_C1   = V2 + 20;              % [kt]  velocidad en C1 y C2
CAS_250  = 250;                  % [kt]  IAS máxima por debajo de FL100
CAS_cl   = 290;                  % [kt]  IAS de ascenso por encima de FL100
M_econ   = 0.78;                 % Mach económico del ascenso
h_cruise = 34982;                % [ft]  techo de crucero (hmax de BADA) = altitud del TOC

elev     = 257;                  % elevación del aeródromo [ft]
dt       = 1;                    % paso de integración [s]

Tr_C1    = 1.0;                  % empuje relativo (T/Tmax) en C1
Tr_C2    = 0.8;                  % empuje relativo en C2
Tr_pth   = 0.8;                  % empuje relativo en los tramos PTH (C31, C32, C42)
ROC_C31  = 1500*FPM2MPS;         % velocidades verticales [m/s]
ROC_C41  = 1500*FPM2MPS;
ROC_C43  =  750*FPM2MPS;
ROC_C5   =  750*FPM2MPS;

%% 2. DATOS DE LA SID
T = readtable('EGCC_SANBA1R.xls','VariableNamingRule','preserve');
sid.name  = string(T{:,2});
sid.hmin  = T{:,5};                                       % [ft]
sid.hmax  = T{:,6};                                       % [ft AMSL]
sid.d     = T{:,11};                                      % distancia acumulada [NM]
sid.isAux = startsWith(sid.name,'Aux','IgnoreCase',true); % puntos auxiliares

sid.iSANBA = find(strcmpi(sid.name,'SANBA'),1);
sid.iHON   = find(strcmpi(sid.name,'HON D58'),1);
sid.iTAB   = find(ismember(upper(sid.name),["TABLY","TALBY"]),1);

sid.hmin(1:sid.iHON-1) = sid.hmin(1:sid.iHON-1) + elev;   % tramo por pendiente -> AMSL
d_SANBA = sid.d(sid.iSANBA);                              % [NM] distancia EGCC -> SANBA

% Altitud de cruce entre CAS constante y Mach constante
h_cross = CrossOverAltitude(CAS_cl, M_econ, h_cruise);    % [ft]

%% 3. PARÁMETROS DE LA AERONAVE (BADA) 
P.g    = G_CONST;   P.elev = elev;
P.M2FT = M2FT;  P.M2NM = M2NM;  P.MPS2KTS = MPS2KTS;  P.MPS2FPM = MPS2FPM;
P.m0   = ac.mass.m_ref;                            % masa inicial (referencia) [kg]
P.W    = P.m0*G_CONST;                             % peso inicial [N] (el peso real se actualiza en cada paso)
P.S    = ac.aero.S;                                % superficie alar [m2]
P.Ctc1 = ac.enginethrust.Ctc1;                     % Tmax = Ctc1*(1 - h/Ctc2 + Ctc3*h^2), h en ft
P.Ctc2 = ac.enginethrust.Ctc2;
P.Ctc3 = ac.enginethrust.Ctc3;

% Polar de Drag,
P.cd0  = [ac.aero.takeoff.Cd0  ac.aero.initialclimb.Cd0  ac.aero.cruise.Cd0];
P.kd2  = 2*[ac.aero.takeoff.Cd2 ac.aero.initialclimb.Cd2 ac.aero.cruise.Cd2]/P.S;  % kd = kd2*W^2 (W variable)
P.Ct   = [1 1 0.95];                               % empuje relativo máximo para cada índice k
P.kb   = 1.4*287.05287*(-0.0065)/(2*G_CONST);      % término del gradiente de temperatura del ESF
P.hcross = h_cross*FT2M;                           % altitud de cruce [m]

% Coeficientes de consumo de BADA (OPF): Cf1 [kg/min/kN], Cf2 [kt]
P.Cf1  = ac.fuel.Cf1;
P.Cf2  = ac.fuel.Cf2;

%% 4. VOLAR LOS TRAMOS -----------------------------------------------------
% Estado x = [tiempo(s)  distancia(m)  altitud(m)  TAS(m/s)  combustible quemado(kg)]
% Registro L: [t(min) s(NM) h(ft) CAS(kt) TAS(kt) Mach ROC(fpm) Tr segment fuelflow(kg/min) fuel(kg acumulado)]
L  = zeros(0,11);
h0 = elev*FT2M;
x  = [0 0 h0 cas2tas(CAS_C1*KTS2MPS,h0) 0];

% C1 y C2: SPD, CAS constante, empuje relativo dado
[L,x] = fly_spd(L,x,(elev+800)*FT2M, 'cas',CAS_C1*KTS2MPS,'Tr',Tr_C1,1,dt,P);
[L,x] = fly_spd(L,x,(elev+3000)*FT2M,'cas',CAS_C1*KTS2MPS,'Tr',Tr_C2,2,dt,P);

% C31: PTH, acelera a 250 kt ascendiendo a ROC_C31 hasta 5000 ft
stop = struct('h',5000*FT2M,'s',0,'wait_cas',false,'cas',CAS_250*KTS2MPS);
[L,x] = fly_pth(L,x,ROC_C31,Tr_pth,stop,3,dt,P);

% C32: PTH, horizontal a 5000 ft, acelera a 250 kt hasta llegar a SANBA
stop = struct('h',-Inf,'s',d_SANBA*NM2M,'wait_cas',true,'cas',CAS_250*KTS2MPS);
[L,x] = fly_pth(L,x,0,Tr_pth,stop,4,dt,P);

% C41: SPD, CAS = 250 kt, ROC dada, hasta FL100
[L,x] = fly_spd(L,x,10000*FT2M,'cas',CAS_250*KTS2MPS,'roc',ROC_C41,5,dt,P);

% C42: PTH, horizontal en FL100, acelera a 290 kt IAS
stop = struct('h',-Inf,'s',0,'wait_cas',true,'cas',CAS_cl*KTS2MPS);
[L,x] = fly_pth(L,x,0,Tr_pth,stop,6,dt,P);

% C43: SPD, CAS = 290 kt, ROC dada, hasta la altitud de cruce
[L,x] = fly_spd(L,x,P.hcross,'cas',CAS_cl*KTS2MPS,'roc',ROC_C43,7,dt,P);

% C5: SPD, Mach = M_econ, ROC dada, hasta la altitud de crucero (TOC)
[L,x] = fly_spd(L,x,h_cruise*FT2M,'mach',M_econ,'roc',ROC_C5,8,dt,P);

%% 5. RESULTADOS --------------------------------------------------------------
names = {'C1','C2','C31','C32','C41','C42','C43','C5'};

fprintf('\n%-5s %8s %8s %9s %8s %8s %8s %9s\n', ...
    'Seg','ds[NM]','dt[min]','h_end[ft]','CAS_end','Tr_min','Tr_max','Fuel[kg]');
for k = 1:8
    r = L(L(:,9)==k,:);
    if isempty(r), continue; end
    fuel_seg = sum(r(:,10))*dt/60;              
    fprintf('%-5s %8.2f %8.2f %9.0f %8.1f %8.2f %8.2f %9.1f\n', names{k}, ...
        r(end,2)-r(1,2), r(end,1)-r(1,1), r(end,3), r(end,4), min(r(:,8)), max(r(:,8)), fuel_seg);
end
toc_row = L(end,:);
fuel_total = x(5);                                  % combustible total quemado hasta el TOC [kg]
fprintf('\nTOC: distancia = %.1f NM, tiempo = %.1f min, altitud = %.0f ft\n', ...
    toc_row(2), toc_row(1), toc_row(3));
fprintf('Combustible quemado hasta el TOC: %.0f kg (%.1f%% del peso de referencia)\n', ...
    fuel_total, 100*fuel_total*G_CONST/P.W);

%% 6. GRÁFICAS ----------------------------------------------------------------
% Colores
c.blue   = [0 0.33 0.65];   
c.red = [0.80 0.10 0.15];
c.orange = [0.93 0.49 0.07];   
c.lblue = [0.89 0.94 0.99];   
c.fg = [0.15 0.15 0.15];

% --- Figura 1: envolvente de la SID + perfil de la aeronave ---
xmax = ceil(max(sid.d)) + 1;
fig = figure('Name','Envolvente SID','Position',[100 100 1000 560]);
try theme(fig,'light'); catch, end        % theme() existe desde R2025a
set(fig,'Color','w');  hold on;

hEnv  = fill([sid.d; flipud(sid.d)], [sid.hmin; flipud(sid.hmax)], c.lblue, 'EdgeColor','none');
hMax  = plot([sid.d; xmax], [sid.hmax; sid.hmax(end)], '--', 'Color',c.red, 'LineWidth',2.5);
hMin  = plot(sid.d, sid.hmin, '-', 'Color',c.blue, 'LineWidth',3);
hProf = plot(L(:,2), L(:,3), '-', 'Color',c.orange, 'LineWidth',2.5);
hFix  = plot(sid.d(~sid.isAux), sid.hmin(~sid.isAux), 'o', 'MarkerSize',9, ...
             'MarkerFaceColor',c.blue, 'MarkerEdgeColor',c.blue);
hAux  = plot(sid.d(sid.isAux), sid.hmin(sid.isAux), 'o', 'MarkerSize',9, ...
             'MarkerFaceColor','w', 'MarkerEdgeColor',c.blue, 'LineWidth',2);
text(sid.d(~sid.isAux), sid.hmin(~sid.isAux)+120, cellstr(sid.name(~sid.isAux)), 'Rotation',60, ...
     'FontWeight','bold', 'FontSize',12, 'Color',c.fg, ...
     'HorizontalAlignment','left', 'VerticalAlignment','bottom');
text(sid.d(sid.isAux), sid.hmin(sid.isAux)+120, cellstr(sid.name(sid.isAux)), 'Rotation',60, ...
     'FontSize',11, 'FontAngle','italic', 'Color',[0.45 0.45 0.45], ...
     'HorizontalAlignment','left', 'VerticalAlignment','bottom');

xlim([0 xmax]);  ylim([0 max(sid.hmax)*1.16]);
xlabel('Distancia acumulada [NM]');  ylabel('Altitud [ft AMSL]');
title('Envolvente de operación SID SANBA1R (EGCC)');
legend([hEnv hMax hMin hProf hFix hAux], ...
       {'Envolvente permitida','Altitud máxima','Altitud mínima','Perfil de la aeronave', ...
        'Fijos publicados','Puntos auxiliares'}, 'Location','southeast');

% --- Figura 2: perfil vertical completo, un color por tramo ---
fig = figure('Name','Perfil vertical','Position',[100 100 1000 560]);
try theme(fig,'light'); catch, end
set(fig,'Color','w');  hold on;

col = lines(8);
for k = 1:8
    r = L(L(:,9)==k,:);
    if ~isempty(r)
        plot(r(:,2), r(:,3), 'Color',col(k,:), 'LineWidth',3, 'DisplayName',names{k});
    end
end
plot(sid.d(sid.iSANBA), sid.hmin(sid.iSANBA), 's', 'MarkerSize',9, ...
     'MarkerFaceColor','k', 'MarkerEdgeColor','k', 'DisplayName','SANBA');
plot(L(end,2), L(end,3), 'p', 'MarkerSize',14, ...
     'MarkerFaceColor',c.red, 'MarkerEdgeColor',c.red, 'DisplayName','TOC');
yline(10000,   '--', 'FL100',     'Color',c.red, 'LineWidth',1.5, 'HandleVisibility','off');
yline(h_cross, '--', 'Crossover', 'Color',c.red, 'LineWidth',1.5, 'HandleVisibility','off');
xlabel('Distancia acumulada [NM]');  ylabel('Altitud [ft]');
title('Perfil vertical SID SANBA1R (EGCC)');
legend('Location','southeast', 'NumColumns',2);

% --- Figura 3: velocidades, ROC y empuje relativo ---
fig = figure('Name','Velocidad y empuje','Position',[100 100 1000 700]);
try theme(fig,'light'); catch, end
set(fig,'Color','w');

subplot(3,1,1); hold on;
plot(L(:,2), L(:,4), 'Color',c.blue,   'LineWidth',2.5);
plot(L(:,2), L(:,5), 'Color',c.orange, 'LineWidth',2.5);
ylabel('Velocidad [kt]');  title('Velocidad, régimen de ascenso y empuje');
legend('CAS','TAS','Location','southeast');

subplot(3,1,2);
plot(L(:,2), L(:,7), 'Color',c.blue, 'LineWidth',2.5);
ylabel('ROC [fpm]');

subplot(3,1,3);
plot(L(:,2), L(:,8), 'Color',c.blue, 'LineWidth',2.5);
ylabel('Tr = T/Tmax');  xlabel('Distancia acumulada [NM]');  ylim([0 1.1]);

% --- Figura 4: consumo instantáneo y combustible acumulado ---
fig = figure('Name','Combustible','Position',[100 100 1000 600]);
try theme(fig,'light'); catch, end
set(fig,'Color','w');

subplot(2,1,1); hold on;
plot(L(:,2), L(:,10), 'Color',c.blue, 'LineWidth',2.5);
ylabel('Consumo [kg/min]');  title('Consumo de combustible en el ascenso (BADA)');

subplot(2,1,2); hold on;
plot(L(:,2), L(:,11), 'Color',c.orange, 'LineWidth',2.5);
for k = 1:numel(names)                      
    i = find(L(:,9)==k, 1);
    if ~isempty(i)
        xline(L(i,2), ':', names{k}, 'Color',[0.5 0.5 0.5], 'LineWidth',1, ...
              'LabelVerticalAlignment','bottom', 'LabelOrientation','horizontal');
    end
end
ylabel('Combustible acumulado [kg]');  xlabel('Distancia acumulada [NM]');

% Estilo
for f = findall(0,'Type','figure')'
    for ax = findall(f,'Type','axes')'
        set(ax, 'Color','w', 'XColor',c.fg, 'YColor',c.fg, 'GridColor',[0 0 0], ...
                'Box','on', 'FontSize',12, 'GridAlpha',0.15, 'Layer','top');
        grid(ax,'on');
        ax.Title.Color = c.fg;  ax.XLabel.Color = c.fg;  ax.YLabel.Color = c.fg;
    end
    for lg = findall(f,'Type','legend')'
        set(lg, 'Color','w', 'TextColor',c.fg, 'EdgeColor',[0.7 0.7 0.7], 'FontSize',11);
    end
end