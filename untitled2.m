disp('Se inițializează conexiunea OPC UA...');
plc_client = opcua('opc.tcp://127.0.0.1:4840');
connect(plc_client);

curatare = onCleanup(@() disconnect(plc_client));

nod_id_produs  = findNodeByName(plc_client.Namespace, 'ID_pentru_MATLAB', '-once');
nod_fio_target = findNodeByName(plc_client.Namespace, 'FIO_target', '-once');
nod_strategie  = findNodeByName(plc_client.Namespace, 'strategie', '-once');
nod_greutate   = findNodeByName(plc_client.Namespace, 'greutateRand', '-once');

ID_VALIDE = [101, 102, 103, 104];

total_locatii = 54;
nr_coloane = 9;
nr_linii = 6;
greutate_curenta = 1.5;

recalc_harta = @(g) arrayfun(@(i) (mod(i-1,nr_coloane)+1) + (floor((i-1)/nr_coloane)+1)*g, 1:total_locatii);
harta_distante = recalc_harta(greutate_curenta);

clase_id    = [101, 102, 103, 104];
frecv_clasa = [1.00, 0.80, 0.40, 0.15];
nr_clasa    = [14, 14, 13, 13];
calc_zone   = @(h) zone_optime(h, frecv_clasa, nr_clasa);
zone_clase  = calc_zone(harta_distante);

vector_pozitii = zeros(1, total_locatii);

disp('Sistem de Optimizare ONLINE. Harta generată cu succes.');
asteapta_eliberare    = false;
depozit_plin_raportat = false;
id_eroare_raportat    = 0;
stare_ant             = [-1 -1];
idx_rr                = 0;
strategie_curenta     = 0;
strategie_ant         = -1;
param_ok              = true;
nume_strat            = {'ABC slotting', 'Cel mai apropiat liber', 'Cube-per-Order (COI)'};

while true
    try
        id_citit = readValue(plc_client, nod_id_produs);
    catch err
        warning('Citire OPC eșuată: %s. Reîncerc...', err.message);
        pause(1);
        continue;
    end

    try
        strategie_curenta = double(readValue(plc_client, nod_strategie));
        g_nou = double(readValue(plc_client, nod_greutate));
        if ~param_ok
            disp('[OK] strategie/greutateRand se citesc din OPC.');
            param_ok = true;
        end
        if strategie_curenta ~= strategie_ant
            idx = max(1, min(3, strategie_curenta + 1));
            fprintf('[STRATEGIE] activă: %d (%s)\n', strategie_curenta, nume_strat{idx});
            strategie_ant = strategie_curenta;
        end
        if abs(g_nou - greutate_curenta) > 1e-6
            greutate_curenta = g_nou;
            harta_distante = recalc_harta(greutate_curenta);
            zone_clase = calc_zone(harta_distante);
            fprintf('[CONFIG] Greutate rand -> %.2f, harta + zone recalculate.\n', greutate_curenta);
        end
    catch
        if param_ok
            disp('[AVERTISMENT] strategie/greutateRand NU sunt expuse in OPC -> folosesc ABC implicit (strategie=0).');
            disp('              Re-descarca PLC-ul cu ele in GVL si expune-le in Symbol Configuration.');
            param_ok = false;
            strategie_curenta = 0;
        end
    end

    stare_now = [double(id_citit), double(asteapta_eliberare)];
    if ~isequal(stare_now, stare_ant)
        fprintf('[DBG] ID=%d | astept=%d\n', stare_now(1), stare_now(2));
        stare_ant = stare_now;
    end

    if id_citit > 0 && ~asteapta_eliberare

        if ~ismember(id_citit, ID_VALIDE)
            if id_eroare_raportat ~= id_citit
                fprintf('[EROARE] ID Necunoscut scanat: %d - Piesa este ignorată.\n', id_citit);
                id_eroare_raportat = id_citit;
            end
            pause(0.2);
            continue;
        end
        id_eroare_raportat = 0;

        fprintf('\n[NOU] Piesa [%d] detectată pe FIO_senzRidic.\n', id_citit);

        rafturi_libere_idx = find(vector_pozitii == 0);
        if isempty(rafturi_libere_idx)
            if ~depozit_plin_raportat
                disp('[CRITIC] Depozitul este 100% plin!');
                depozit_plin_raportat = true;
            end
            pause(0.5);
            continue;
        end
        depozit_plin_raportat = false;

        distante_libere = harta_distante(rafturi_libere_idx);
        [~, sortare] = sort(distante_libere, 'ascend');
        rafturi_libere_ordonate = rafturi_libere_idx(sortare);

        raft_ales = 0;
        if strategie_curenta == 1
            raft_ales = rafturi_libere_ordonate(1);
        elseif strategie_curenta == 2
            idx_clasa    = find(clase_id == id_citit, 1);
            rafturi_zona = zone_clase{idx_clasa};
            libere_zona  = rafturi_zona(vector_pozitii(rafturi_zona) == 0);
            if ~isempty(libere_zona)
                raft_ales = libere_zona(1);
            else
                raft_ales = rafturi_libere_ordonate(1);
            end
        else
            if id_citit == 101 || id_citit == 102
                raft_ales = rafturi_libere_ordonate(1);
            elseif id_citit == 103
                idx_mijloc = max(1, floor(length(rafturi_libere_ordonate)/2));
                raft_ales = rafturi_libere_ordonate(idx_mijloc);
            elseif id_citit == 104
                raft_ales = rafturi_libere_ordonate(end);
            end
        end

        if raft_ales == 0
            raft_ales = rafturi_libere_ordonate(1);
            disp('  -> [AVERTISMENT] Slotting ignorat. Folosim Fallback.');
        end

        idx_s = max(1, min(3, strategie_curenta + 1));
        fprintf('  -> ALOCAT: Raftul %d (Scor %.1f) [strategie: %s]\n', raft_ales, harta_distante(raft_ales), nume_strat{idx_s});

        try
            writeValue(plc_client, nod_fio_target, int16(raft_ales));
            vector_pozitii(raft_ales) = 1;
            asteapta_eliberare = true;
        catch err
            warning('Scriere OPC eșuată: %s. Anulez alocarea raftului %d.', err.message, raft_ales);
            pause(1);
            continue;
        end

    elseif id_citit == 0 && asteapta_eliberare
        disp('[HANDSHAKE] Macaraua a finalizat ciclul complet. Gata pentru următoarea.');
        asteapta_eliberare = false;
    end

    pause(0.1);
end

function zone = zone_optime(harta, frecv, nr)
    [~, ordine] = sort(harta, 'ascend');
    [~, ord_f]  = sort(frecv, 'descend');
    zone = cell(1, numel(frecv));
    poz = 1;
    for r = 1:numel(ord_f)
        c     = ord_f(r);
        ultim = min(poz + nr(c) - 1, numel(ordine));
        zone{c} = ordine(poz:ultim);
        poz = ultim + 1;
    end
end
