import Foundation

/// Un file .xlsx con uno o più fogli, scritto senza librerie esterne.
///
/// Un xlsx è un archivio zip di file XML: qui ci sono solo quelli obbligatori.
public enum Excel {
    public static func file(_ fogli: [Foglio]) -> Data {
        var zip = Zip()
        let numeri = fogli.indices.map { $0 + 1 }

        zip.aggiungi("[Content_Types].xml", xml("""
            <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">\
            <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>\
            <Default Extension="xml" ContentType="application/xml"/>\
            <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>\
            <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>\
            \(numeri.map { #"<Override PartName="/xl/worksheets/sheet\#($0).xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>"# }.joined())\
            </Types>
            """))
        zip.aggiungi("_rels/.rels", xml("""
            <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\
            <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>\
            </Relationships>
            """))
        zip.aggiungi("xl/workbook.xml", xml("""
            <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">\
            <sheets>\(zip2(fogli, numeri).map { #"<sheet name="\#(nomeFoglio($0))" sheetId="\#($1)" r:id="rId\#($1)"/>"# }.joined())</sheets></workbook>
            """))
        zip.aggiungi("xl/_rels/workbook.xml.rels", xml("""
            <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\
            \(numeri.map { #"<Relationship Id="rId\#($0)" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet\#($0).xml"/>"# }.joined())\
            <Relationship Id="rId\(fogli.count + 1)" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>\
            </Relationships>
            """))
        // Stili: 0 normale, 1 intestazione, 2 data, 3 importo.
        zip.aggiungi("xl/styles.xml", xml("""
            <styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">\
            <fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>\
            <fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>\
            <borders count="1"><border/></borders>\
            <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>\
            <cellXfs count="4"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>\
            <xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>\
            <xf numFmtId="14" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>\
            <xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs>\
            <cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>\
            </styleSheet>
            """))
        for (foglio, numero) in zip2(fogli, numeri) {
            zip.aggiungi("xl/worksheets/sheet\(numero).xml", xml(contenuto(foglio)))
        }
        return zip.dati
    }

    private static func contenuto(_ foglio: Foglio) -> String {
        let larghezze = foglio.intestazioni.indices.map { colonna -> Int in
            let testi = foglio.righe.prefix(500).map { riga -> Int in
                if case .testo(let testo) = riga[colonna] { testo.count } else { 11 }
            }
            return min(40, max(foglio.intestazioni[colonna].count, testi.max() ?? 0) + 3)
        }
        var esito = #"<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">"#
        esito += #"<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>"#
        esito += "<cols>" + larghezze.enumerated().map { #"<col min="\#($0 + 1)" max="\#($0 + 1)" width="\#($1)" customWidth="1"/>"# }.joined() + "</cols><sheetData>"
        esito += riga(1, foglio.intestazioni.map { .testo($0) }, stile: 1)
        for (numero, celle) in foglio.righe.enumerated() { esito += riga(numero + 2, celle, stile: nil) }
        esito += "</sheetData>"
        if !foglio.righe.isEmpty {
            esito += #"<autoFilter ref="A1:\#(lettera(foglio.intestazioni.count - 1))\#(foglio.righe.count + 1)"/>"#
        }
        return esito + "</worksheet>"
    }

    private static func riga(_ numero: Int, _ celle: [Foglio.Cella], stile: Int?) -> String {
        let contenuto = celle.enumerated().map { colonna, cella -> String in
            let posto = "\(lettera(colonna))\(numero)"
            switch cella {
            case .vuota: return ""
            case .testo(let testo):
                return testo.isEmpty ? "" : #"<c r="\#(posto)" s="\#(stile ?? 0)" t="inlineStr"><is><t xml:space="preserve">\#(protetto(testo))</t></is></c>"#
            case .data(let data):
                // Excel conta i giorni dal 30 dicembre 1899.
                return #"<c r="\#(posto)" s="2"><v>\#(data.giorniDal1970 + 25_569)</v></c>"#
            case .importo(let importo):
                return #"<c r="\#(posto)" s="3"><v>\#(importo.dueDecimali)</v></c>"#
            }
        }
        return #"<row r="\#(numero)">"# + contenuto.joined() + "</row>"
    }

    private static func lettera(_ colonna: Int) -> String {
        String(UnicodeScalar(UInt8(65 + colonna)))  // fino alla Z: le colonne sono meno di venti
    }

    /// Excel rifiuta i nomi di foglio lunghi o con certi segni.
    private static func nomeFoglio(_ foglio: Foglio) -> String {
        protetto(String(foglio.nome.filter { !"[]:*?/\\".contains($0) }.prefix(31)))
    }

    private static func protetto(_ testo: String) -> String {
        var esito = ""
        for c in testo.unicodeScalars {
            switch c {
            case "&": esito += "&amp;"
            case "<": esito += "&lt;"
            case ">": esito += "&gt;"
            case "\"": esito += "&quot;"
            // I caratteri di controllo renderebbero il file illeggibile.
            case _ where c.value < 32 && c != "\n" && c != "\t": continue
            default: esito.unicodeScalars.append(c)
            }
        }
        return esito
    }

    private static func xml(_ contenuto: String) -> Data {
        Data((#"<?xml version="1.0" encoding="UTF-8" standalone="yes"?>"# + "\n" + contenuto).utf8)
    }

    private static func zip2<A, B>(_ a: [A], _ b: [B]) -> [(A, B)] { Array(Swift.zip(a, b)) }
}

/// Un archivio zip senza compressione.
struct Zip {
    private var corpo = Data()
    private var indice = Data()
    private var quanti = 0

    mutating func aggiungi(_ nome: String, _ contenuto: Data) {
        let nomeByte = Data(nome.utf8)
        let posizione = corpo.count
        var comune = Data()
        comune.scrivi16(20)       // versione necessaria
        comune.scrivi16(0x0800)   // nomi in UTF-8
        comune.scrivi16(0)        // nessuna compressione
        comune.scrivi16(0)        // ora
        comune.scrivi16(0x0021)   // 1 gennaio 1980: a parità di dati il file è identico
        comune.scrivi32(Self.crc32(contenuto))
        comune.scrivi32(UInt32(contenuto.count))
        comune.scrivi32(UInt32(contenuto.count))
        comune.scrivi16(UInt16(nomeByte.count))
        comune.scrivi16(0)

        corpo.scrivi32(0x0403_4B50)
        corpo += comune + nomeByte + contenuto

        indice.scrivi32(0x0201_4B50)
        indice.scrivi16(20)
        indice += comune
        indice.scrivi16(0)
        indice.scrivi16(0)
        indice.scrivi16(0)
        indice.scrivi32(0)
        indice.scrivi32(UInt32(posizione))
        indice += nomeByte
        quanti += 1
    }

    var dati: Data {
        var fine = Data()
        fine.scrivi32(0x0605_4B50)
        fine.scrivi16(0)
        fine.scrivi16(0)
        fine.scrivi16(UInt16(quanti))
        fine.scrivi16(UInt16(quanti))
        fine.scrivi32(UInt32(indice.count))
        fine.scrivi32(UInt32(corpo.count))
        fine.scrivi16(0)
        return corpo + indice + fine
    }

    private static let tabellaCRC: [UInt32] = (0..<256).map { indice in
        (0..<8).reduce(UInt32(indice)) { valore, _ in valore & 1 == 1 ? 0xEDB8_8320 ^ (valore >> 1) : valore >> 1 }
    }

    static func crc32(_ dati: Data) -> UInt32 {
        ~dati.reduce(0xFFFF_FFFF) { tabellaCRC[Int(($0 ^ UInt32($1)) & 0xFF)] ^ ($0 >> 8) }
    }
}

extension Data {
    fileprivate mutating func scrivi16(_ numero: UInt16) {
        Swift.withUnsafeBytes(of: numero.littleEndian) { append(contentsOf: $0) }
    }

    fileprivate mutating func scrivi32(_ numero: UInt32) {
        Swift.withUnsafeBytes(of: numero.littleEndian) { append(contentsOf: $0) }
    }
}
