clear; clc; close all;

fisier = 'C:\Users\vladp\.node-red\latente.csv';
if ~isfile(fisier)
    error('Nu gasesc fisierul: %s\nRuleaza intai dashboard-ul ca sa genereze date.', fisier);
end

T = readtable(fisier, 'Delimiter', ',', 'ReadVariableNames', false, ...
              'TextType', 'string');

lat = double(T.Var2);
lat = lat(~isnan(lat));

try
    t = datetime(T.Var1, 'InputFormat', "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", ...
                 'TimeZone', 'UTC');
    t = t(~isnan(lat) | true);
    t = t(1:numel(lat));
    timp_valid = true;
catch
    t = (1:numel(lat))';
    timp_valid = false;
end

n = numel(lat);
if n == 0
    error('Fisierul nu contine date valide.');
end

medie   = mean(lat);
mediana = median(lat);
sigma   = std(lat);
minim   = min(lat);
maxim   = max(lat);
p50 = percentila(lat, 50);
p90 = percentila(lat, 90);
p95 = percentila(lat, 95);
p99 = percentila(lat, 99);

fprintf('==================================================\n');
fprintf('   ANALIZA LATENTA  (n = %d esantioane)\n', n);
fprintf('==================================================\n');
fprintf('  Minim          : %6.1f ms\n', minim);
fprintf('  Medie          : %6.1f ms\n', medie);
fprintf('  Mediana (p50)  : %6.1f ms\n', mediana);
fprintf('  Maxim          : %6.1f ms\n', maxim);
fprintf('  Jitter (sigma) : %6.1f ms\n', sigma);
fprintf('  --------------------------------\n');
fprintf('  p90            : %6.1f ms\n', p90);
fprintf('  p95            : %6.1f ms\n', p95);
fprintf('  p99            : %6.1f ms\n', p99);
fprintf('  --------------------------------\n');
prag_varf = 1000;
n_varf  = sum(lat > prag_varf);
proc_varf = 100 * n_varf / n;
fprintf('  Varfuri reconectare (>%d ms): %d  (%.1f%%)\n', prag_varf, n_varf, proc_varf);
fprintf('  LATENTA TIPICA (mediana)     : %6.1f ms  <-- valoarea de raportat\n', mediana);
fprintf('==================================================\n');

figure('Name', 'Histograma latenta', 'Color', 'w');
histogram(lat, 'Normalization', 'probability', 'FaceColor', [0.2 0.5 0.8]);
hold on;
xline(medie, 'r-',  sprintf('medie %.0f ms', medie), 'LineWidth', 2, 'LabelOrientation','horizontal');
xline(p95,   'm--', sprintf('p95 %.0f ms', p95),   'LineWidth', 2, 'LabelOrientation','horizontal');
xlabel('Latenta [ms]'); ylabel('Probabilitate');
title('Distributia latentei OPC (Node-RED \leftrightarrow PLC)');
grid on; hold off;

figure('Name', 'Latenta in timp', 'Color', 'w');
plot(t, lat, '-', 'Color', [0.2 0.5 0.8]); hold on;
yline(medie, 'r-', 'medie', 'LineWidth', 1.5);
yline(p95, 'm--', 'p95', 'LineWidth', 1.5);
if timp_valid, xlabel('Timp'); else, xlabel('Esantion'); end
ylabel('Latenta [ms]');
title('Evolutia latentei in timp');
grid on; hold off;

figure('Name', 'CDF latenta', 'Color', 'w');
x = sort(lat);
y = (1:n)' / n;
plot(x, y, 'LineWidth', 2, 'Color', [0.2 0.5 0.8]); hold on;
yline(0.95, 'm--', '95%');
xlabel('Latenta [ms]'); ylabel('Fractiune cumulativa');
title('Functia de distributie cumulativa (CDF)');
grid on; ylim([0 1]); hold off;

fprintf('\nGata. 3 figuri generate. Le poti salva cu: exportgraphics(gcf,''hist.png'')\n');

function p = percentila(v, pct)
    v = sort(v(:));
    if isempty(v), p = NaN; return; end
    idx = max(1, min(numel(v), ceil(pct/100 * numel(v))));
    p = v(idx);
end
