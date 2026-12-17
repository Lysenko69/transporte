function wp = wp_fijo(nombre, lat_str, lon_str)
% Funcion: wp_fijo(nombre, lat_str, lon_str)
% Parametros de entrada:
%   nombre  = string, nombre del fijo
%   lat_str = string, latitud sexagesimal  ('N053°21''25.00"')
%   lon_str = string, longitud sexagesimal ('W002°15''44.00"')
% Parametros de salida:
%   wp = struct con name, lat, lon (grados decimales)
wp = create_wp();
wp.name = nombre;
wp.lat  = sex2dec(lat_str);
wp.lon  = sex2dec(lon_str);
end