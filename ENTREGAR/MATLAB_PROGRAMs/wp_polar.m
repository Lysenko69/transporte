function wp = wp_polar(nombre, ref, dist_NM, rumbo)
% Funcion: wp_polar(nombre, ref, dist_NM, rumbo)
% Parametros de entrada:
%   nombre  = string, nombre del fijo
%   ref     = struct con lat y lon del punto de referencia
%   dist_NM = double, distancia desde la referencia [NM]
%   rumbo   = double, rumbo desde la referencia [grados]
% Parametros de salida:
%   wp = struct con name, lat, lon (grados decimales)
wp = create_wp();
wp.name = nombre;
[wp.lat, wp.lon] = orto_reckon(ref.lat, ref.lon, dist_NM*1852, rumbo);
end