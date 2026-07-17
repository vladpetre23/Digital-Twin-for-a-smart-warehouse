clear; clc; close all;

prag_varf = 1000;

director = 'C:\Users\vladp\.node-red\';
scenarii = {
    'baseline.csv',   'Baseline';
    'stress50.csv',   'Stress 50';
    'stress200.csv',  'Stress 200';
    'stress500.csv',  'Stress 500';
    'stress1000.csv', 'Stress 1000';
};

data = {}; etichete = {};
for k = 1:size(scenarii,1)
    f = fullfile(director, scenarii{k,1});
    if isfile(f)
        T = readtable(f, 'Delimiter', ',', 'ReadVariableNames', false, 'TextType', 'string');
        v = double(T.Var2); v = v(~isnan(v));
        if ~isempty(v)
            data{end+1}     = v;
            etichete{end+1} = scenarii{k,2};
        end
    else
        fprintf('(sar peste, lipseste) %s\n', f);
    end
end
if isempty(data)
    error('Niciun fisier CSV gasit. Verifica numele/calea din variabila "scenarii".');
end

ns = numel(data);
culori = lines(ns);

fprintf('\n%-13s %6s %6s %6s %7s %6s %6s %6s %6s\n', ...
        'Scenariu','n','min','medie','median','p95','max','sigma','varf%');
fprintf('%s\n', repmat('-', 1, 72));
stat = zeros(ns, 8);
for i = 1:ns
    v = data{i};
    stat(i,:) = [numel(v), min(v), mean(v), median(v), percentila(v,95), ...
                 max(v), std(v), 100*sum(v > prag_varf)/numel(v)];
    fprintf('%-13s %6d %6.0f %6.0f %7.0f %6.0f %6.0f %6.0f %5.1f%%\n', ...
            etichete{i}, stat(i,1), stat(i,2), stat(i,3), stat(i,4), ...
            stat(i,5), stat(i,6), stat(i,7), stat(i,8));
end
fprintf('\nMediana = latenta tipica (de raportat). varf%% = cat de des apar reconectarile.\n');

figure('Name','CDF comparativ','Color','w'); hold on;
for i = 1:ns
    x = sort(data{i});  y = (1:numel(x))' / numel(x);
    plot(x, y, 'LineWidth', 2, 'Color', culori(i,:), 'DisplayName', etichete{i});
end
yline(0.95, 'k--', '95%', 'HandleVisibility', 'off');
xlabel('Latenta [ms]'); ylabel('Fractiune cumulativa');
title('CDF latenta - comparatie scenarii'); legend('Location','southeast');
grid on; ylim([0 1]); hold off;

figure('Name','Statistici comparative','Color','w');
M = [stat(:,4), stat(:,5), stat(:,6)];
bar(M, 'grouped');
set(gca, 'XTickLabel', etichete);
ylabel('Latenta [ms]'); title('Latenta: mediana / p95 / max pe scenariu');
legend({'mediana','p95','max'}, 'Location','northwest'); grid on;

figure('Name','Histograme','Color','w'); hold on;
for i = 1:ns
    histogram(data{i}, 'Normalization','probability', 'DisplayStyle','stairs', ...
              'EdgeColor', culori(i,:), 'LineWidth', 2, 'DisplayName', etichete{i});
end
xlabel('Latenta [ms]'); ylabel('Probabilitate');
title('Distributia latentei - comparatie'); legend('show'); grid on; hold off;

idxNum = []; loads = [];
for i = 1:ns
    num = regexp(etichete{i}, '\d+', 'match', 'once');
    if ~isempty(num), idxNum(end+1) = i; loads(end+1) = str2double(num); end
end
if numel(idxNum) >= 2
    [loads, o] = sort(loads);  idxNum = idxNum(o);
    figure('Name','Latenta vs sarcina','Color','w');
    plot(loads, stat(idxNum,4), '-o', 'LineWidth', 2, 'DisplayName', 'mediana'); hold on;
    plot(loads, stat(idxNum,5), '-s', 'LineWidth', 2, 'DisplayName', 'p95');
    plot(loads, stat(idxNum,6), '-^', 'LineWidth', 2, 'DisplayName', 'max');
    xlabel('Numar cereri in rafala'); ylabel('Latenta [ms]');
    title('Latenta in functie de sarcina (degradare sub incarcare)');
    legend('Location','northwest'); grid on; hold off;
end

fprintf('\nGata. Figuri generate + tabel comparativ.\n');
fprintf('Salveaza o figura cu: exportgraphics(gcf, ''comparatie.png'', ''Resolution'', 300)\n');

function p = percentila(v, pct)
    v = sort(v(:));
    if isempty(v), p = NaN; return; end
    idx = max(1, min(numel(v), ceil(pct/100 * numel(v))));
    p = v(idx);
end
