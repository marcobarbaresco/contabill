/// Le versioni dell'archivio. Ognuna parte dai dati della precedente.
///
/// Una versione già pubblicata non si modifica più: se serve un cambiamento, se
/// ne aggiunge un'altra in fondo.
enum Schema {
    static let versioni = [prima, seconda, terza]

    /// Sette tabelle, più quelle che collegano i tag e le pause.
    private static let prima = """
        CREATE TABLE categoria (
            id TEXT PRIMARY KEY NOT NULL,
            nome TEXT NOT NULL,
            tinta TEXT NOT NULL,
            ordine INTEGER NOT NULL,
            aggiornato REAL NOT NULL,
            eliminato INTEGER NOT NULL
        );
        CREATE TABLE tag (
            id TEXT PRIMARY KEY NOT NULL,
            nome TEXT NOT NULL,
            aggiornato REAL NOT NULL,
            eliminato INTEGER NOT NULL
        );
        CREATE TABLE metodo_pagamento (
            id TEXT PRIMARY KEY NOT NULL,
            nome TEXT NOT NULL,
            tipo TEXT NOT NULL,
            scadenza TEXT,
            aggiornato REAL NOT NULL,
            eliminato INTEGER NOT NULL
        );
        CREATE TABLE servizio (
            id TEXT PRIMARY KEY NOT NULL,
            nome TEXT NOT NULL,
            categoria_id TEXT REFERENCES categoria(id),
            pagina_disdetta TEXT,
            note TEXT NOT NULL,
            aggiornato REAL NOT NULL,
            eliminato INTEGER NOT NULL
        );
        CREATE TABLE abbonamento (
            id TEXT PRIMARY KEY NOT NULL,
            servizio_id TEXT NOT NULL REFERENCES servizio(id),
            ogni INTEGER NOT NULL CHECK (ogni > 0),
            unita TEXT NOT NULL,
            inizio TEXT NOT NULL,
            fine_prova TEXT,
            preavviso INTEGER NOT NULL,
            impegno INTEGER,
            impegno_si_rinnova INTEGER NOT NULL,
            metodo_id TEXT REFERENCES metodo_pagamento(id),
            avviso INTEGER,
            disdetto_il TEXT,
            attivo_fino TEXT,
            aggiornato REAL NOT NULL,
            eliminato INTEGER NOT NULL
        );
        CREATE TABLE prezzo (
            id TEXT PRIMARY KEY NOT NULL,
            abbonamento_id TEXT NOT NULL REFERENCES abbonamento(id),
            centesimi INTEGER NOT NULL,
            originale INTEGER,
            valuta TEXT,
            dal TEXT NOT NULL,
            aggiornato REAL NOT NULL,
            eliminato INTEGER NOT NULL
        );
        CREATE TABLE addebito (
            id TEXT PRIMARY KEY NOT NULL,
            servizio_id TEXT NOT NULL REFERENCES servizio(id),
            abbonamento_id TEXT REFERENCES abbonamento(id),
            data TEXT NOT NULL,
            centesimi INTEGER NOT NULL,
            originale INTEGER,
            valuta TEXT,
            metodo_id TEXT REFERENCES metodo_pagamento(id),
            stato TEXT NOT NULL,
            origine TEXT NOT NULL,
            scadenza TEXT,
            nota TEXT NOT NULL,
            aggiornato REAL NOT NULL,
            eliminato INTEGER NOT NULL
        );
        CREATE UNIQUE INDEX addebito_una_volta_per_scadenza
            ON addebito(abbonamento_id, scadenza) WHERE scadenza IS NOT NULL;
        CREATE INDEX addebito_per_data ON addebito(data);

        CREATE TABLE servizio_tag (
            servizio_id TEXT NOT NULL REFERENCES servizio(id) ON DELETE CASCADE,
            tag_id TEXT NOT NULL REFERENCES tag(id),
            PRIMARY KEY (servizio_id, tag_id)
        ) WITHOUT ROWID;
        CREATE TABLE addebito_tag (
            addebito_id TEXT NOT NULL REFERENCES addebito(id) ON DELETE CASCADE,
            tag_id TEXT NOT NULL REFERENCES tag(id),
            PRIMARY KEY (addebito_id, tag_id)
        ) WITHOUT ROWID;
        CREATE TABLE pausa (
            abbonamento_id TEXT NOT NULL REFERENCES abbonamento(id) ON DELETE CASCADE,
            dal TEXT NOT NULL,
            al TEXT,
            PRIMARY KEY (abbonamento_id, dal)
        ) WITHOUT ROWID;
        """

    /// Avvisi e preavvisi anche in ore, settimane e mesi, non più solo in giorni.
    private static let seconda = """
        ALTER TABLE abbonamento ADD COLUMN preavviso_unita TEXT NOT NULL DEFAULT 'giorno';
        ALTER TABLE abbonamento ADD COLUMN avviso_unita TEXT NOT NULL DEFAULT 'giorno';
        UPDATE abbonamento SET preavviso = preavviso / 7, preavviso_unita = 'settimana' WHERE preavviso IN (7, 14);
        UPDATE abbonamento SET avviso = avviso / 7, avviso_unita = 'settimana' WHERE avviso IN (7, 14);
        """

    /// PayPal, Apple e simili possono addebitare su una carta o su un conto.
    private static let terza = """
        ALTER TABLE metodo_pagamento ADD COLUMN addebita_su TEXT REFERENCES metodo_pagamento(id);
        """
}
