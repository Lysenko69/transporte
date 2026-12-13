
function [L,x] = fly_pth(L,x,roc,Tr,stop,seg,dt,P)
% FLY_PTH  Tramo PTH: velocidad vertical (0 = horizontal) y empuje relativo dados; la
% velocidad varía libremente: dV/dt = g*((T-D)/W - sin(gam)), con sin(gam) = roc/V.
% Al alcanzar la CAS objetivo se mantiene (Tr se reduce según haga falta).
% El tramo continúa mientras  h < stop.h  O  s < stop.s  O  (stop.wait_cas Y CAS < stop.cas).
% Consumo: BADA, f = Cf1*(1 + TAS[kt]/Cf2)*T[kN]  [kg/min], con el empuje realmente usado.
% Input:
%   L    = matriz, registro de los tramos anteriores (11 columnas, ver script principal)
%   x    = [tiempo(s) distancia(m) altitud(m) TAS(m/s) combustible(kg)], estado al inicio del tramo
%   roc  = double, velocidad vertical [m/s] (0 = vuelo horizontal)
%   Tr   = double, empuje relativo T/Tmax
%   stop = struct con las condiciones de fin: h [m], s [m], wait_cas [logical], cas [m/s]
%   seg  = integer, número de tramo que se guarda en la columna 9 del registro
%   dt   = double, paso de integración [s]
%   P    = struct, parámetros de la aeronave
% Output:
%   L = matriz, registro con las filas de este tramo añadidas
%   x = estado al final del tramo

    buf     = zeros(20000,11);
    n       = 0;
    holding = false;

    while true
        h = x(3);  V = x(4);
        rho  = getAtmosphericData(h);
        hft  = h*P.M2FT;
        Tmax = P.Ctc1*(1 - hft/P.Ctc2 + P.Ctc3*hft^2);
        k    = 3 - (hft - P.elev < 2000) - (hft - P.elev < 400);   % índice de la polar
        [cas,M] = tas2cas(V,h);

        if ~( h < stop.h || x(2) < stop.s || (stop.wait_cas && cas < stop.cas - 0.01) )
            break;
        end

        sg = roc/V;                                       % sen(ángulo de trayectoria)
        cg = sqrt(1 - sg^2);
        W  = (P.m0 - x(5))*P.g;                           % peso actual [N] (masa - combustible quemado)
        D  = 0.5*rho*V^2*P.S*P.cd0(k) + P.kd2(k)*W^2/(rho*V^2);

        % aceleración libre con el Tr dado
        Tr_u = Tr;
        Vdot = P.g*((Tr*Tmax - D)/W - sg);
        if cas >= stop.cas && Vdot > 0
            holding = true;                               % CAS objetivo alcanzada: se mantiene
        end
        if holding                                        % CAS constante a lo largo de la trayectoria
            m2   = M^2;
            ESF  = 1/(1 + P.kb*m2 + (1+0.2*m2)^(-2.5)*((1+0.2*m2)^3.5 - 1));
            Tr_h = (D + W*sg/ESF)/Tmax;                 % empuje que mantiene la CAS constante
            if Tr_h <= Tr                                 % (si no hay empuje suficiente, se mantiene Tr)
                Tr_u = Tr_h;
                Vdot = P.g*sg*(1/ESF - 1);                % la TAS crece al ascender a CAS constante
            end
        end

        % consumo de combustible con el empuje realmente usado [kg/s]
        ff = P.Cf1*(1 + V*P.MPS2KTS/P.Cf2)*(Tr_u*Tmax/1000)/60;

        n = n + 1;
        buf(n,:) = [x(1)/60, x(2)*P.M2NM, hft, cas*P.MPS2KTS, V*P.MPS2KTS, ...
                    M, roc*P.MPS2FPM, Tr_u, seg, ff*60, x(5)];
        x = [x(1)+dt, x(2)+V*cg*dt, h+roc*dt, V+Vdot*dt, x(5)+ff*dt];
    end
    L = [L; buf(1:n,:)];
end