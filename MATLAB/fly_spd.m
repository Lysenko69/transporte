
function [L,x] = fly_spd(L,x,h_end,mode,val,known,kval,seg,dt,P)
% FLY_SPD  Tramo SPD: ascenso a CAS o Mach constante hasta h_end.
%   known 'Tr'  : kval = empuje relativo  -> ROC = ESF*(T-D)*V/W
%   known 'roc' : kval = ROC [m/s]        -> T = W*(ROC/V + Vdot/g) + D, con Vdot = (1/ESF-1)*g*ROC/V
% Si el Tr necesario queda fuera de [0,Ct] se limita y se recalcula la ROC.
% Consumo: BADA, f = Cf1*(1 + TAS[kt]/Cf2)*T[kN]  [kg/min].
% Input:
%   L     = matriz, registro de los tramos anteriores (11 columnas, ver script principal)
%   x     = [tiempo(s) distancia(m) altitud(m) TAS(m/s) combustible(kg)], estado al inicio del tramo
%   h_end = double, altitud final [m]
%   mode  = string, 'cas' o 'mach' (velocidad que se mantiene constante)
%   val   = double, CAS [m/s] o número de Mach
%   known = string, 'Tr' o 'roc' (segundo grado de libertad del tramo)
%   kval  = double, empuje relativo o velocidad vertical [m/s], según known
%   seg   = integer, número de tramo que se guarda en la columna 9 del registro
%   dt    = double, paso de integración [s]
%   P     = struct, parámetros de la aeronave
% Output:
%   L = matriz, registro con las filas de este tramo añadidas
%   x = estado al final del tramo

    isTr    = strcmp(known,'Tr');
    byCAS   = strcmp(mode,'cas');
    buf     = zeros(20000,11);
    n       = 0;

    while x(3) < h_end
        h = x(3);
        [rho,~,~,a] = getAtmosphericData(h);
        hft  = h*P.M2FT;
        Tmax = P.Ctc1*(1 - hft/P.Ctc2 + P.Ctc3*hft^2);
        k    = 3 - (hft - P.elev < 2000) - (hft - P.elev < 400);   % índice de la polar
        Ct   = P.Ct(k);

        % velocidades
        if byCAS
            cas = val;   [V,M] = cas2tas(cas,h);
        else
            M = val;     V = M*a;   cas = tas2cas(V,h);
        end

        W  = (P.m0 - x(5))*P.g;                           % peso actual [N] (masa - combustible quemado)
        D = 0.5*rho*V^2*P.S*P.cd0(k) + P.kd2(k)*W^2/(rho*V^2);

        % factor de reparto de energía (troposfera): CAS constante por debajo de la
        % altitud de cruce, Mach constante por encima
        m2 = M^2;
        if h < P.hcross
            ESF = 1/(1 + P.kb*m2 + (1+0.2*m2)^(-2.5)*((1+0.2*m2)^3.5 - 1));
        else
            ESF = 1/(1 + P.kb*m2);
        end

        if isTr
            Tr  = kval;
            roc = ESF*(Tr*Tmax - D)*V/W;
        else
            roc  = kval;
            Vdot = (1/ESF - 1)*P.g*roc/V;
            Tr   = (W*(roc/V + Vdot/P.g) + D)/Tmax;
            if Tr > Ct || Tr < 0                          % empuje insuficiente (o excesivo)
                Tr  = min(max(Tr,0),Ct);
                roc = ESF*(Tr*Tmax - D)*V/W;
            end
        end

        % consumo de combustible [kg/s]
        ff = P.Cf1*(1 + V*P.MPS2KTS/P.Cf2)*(Tr*Tmax/1000)/60;

        n = n + 1;
        buf(n,:) = [x(1)/60, x(2)*P.M2NM, hft, cas*P.MPS2KTS, V*P.MPS2KTS, ...
                    M, roc*P.MPS2FPM, Tr, seg, ff*60, x(5)];
        x = [x(1)+dt, x(2)+sqrt(V^2-roc^2)*dt, h+roc*dt, V, x(5)+ff*dt];
    end
    L = [L; buf(1:n,:)];
end
