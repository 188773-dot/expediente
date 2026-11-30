// Widget do Expediente para iPhone (WidgetKit + SwiftUI).
//
// Este arquivo precisa ser adicionado a um "Widget Extension" no Xcode (só dá para fazer num Mac).
// O passo a passo está em docs/WIDGET_IOS.md. Os dados vêm do app Flutter pelo pacote home_widget,
// via App Group "group.br.edu.upf.expediente" (mesmas chaves do Android: titulo, detalhe,
// trabalhadoMs, contando, salvoEmMs).

import SwiftUI
import WidgetKit

private let grupo = "group.br.edu.upf.expediente"

struct EntradaExpediente: TimelineEntry {
    let date: Date
    let titulo: String
    let detalhe: String
    /// Momento em que o cronômetro "começou", para o Text(_:style: .timer) contar sozinho.
    let inicioCronometro: Date?
    /// Tempo trabalhado fixo, quando o cronômetro está parado (intervalo ou fim do dia).
    let trabalhadoParado: TimeInterval
}

struct Provedor: TimelineProvider {
    func placeholder(in context: Context) -> EntradaExpediente {
        EntradaExpediente(date: Date(), titulo: "Trabalhando", detalhe: "Jornada fecha às 17h48",
                          inicioCronometro: Date().addingTimeInterval(-3 * 3600), trabalhadoParado: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (EntradaExpediente) -> Void) {
        completion(ler())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EntradaExpediente>) -> Void) {
        // O app pede atualização a cada batida; esta é só uma garantia a cada 30 minutos.
        let proxima = Calendar.current.date(byAdding: .minute, value: 30, to: Date())!
        completion(Timeline(entries: [ler()], policy: .after(proxima)))
    }

    private func ler() -> EntradaExpediente {
        let dados = UserDefaults(suiteName: grupo)
        let titulo = dados?.string(forKey: "titulo") ?? "Expediente"
        let detalhe = dados?.string(forKey: "detalhe") ?? "Toque para registrar o ponto"
        let trabalhadoMs = Double(dados?.string(forKey: "trabalhadoMs") ?? "0") ?? 0
        let contando = dados?.string(forKey: "contando") == "true"
        let salvoEmMs = Double(dados?.string(forKey: "salvoEmMs") ?? "0") ?? 0
        let salvoEm = Date(timeIntervalSince1970: salvoEmMs / 1000)
        let inicio = contando ? salvoEm.addingTimeInterval(-trabalhadoMs / 1000) : nil
        return EntradaExpediente(date: Date(), titulo: titulo, detalhe: detalhe,
                                 inicioCronometro: inicio, trabalhadoParado: trabalhadoMs / 1000)
    }
}

struct VisaoExpediente: View {
    let entrada: EntradaExpediente

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(entrada.titulo).font(.headline)
                Spacer()
                Text(entrada.date, style: .time).font(.caption)
            }
            if let inicio = entrada.inicioCronometro {
                Text(inicio, style: .timer).font(.system(size: 30, weight: .semibold)).monospacedDigit()
            } else {
                Text(formatar(entrada.trabalhadoParado)).font(.system(size: 30, weight: .semibold)).monospacedDigit()
            }
            Text(entrada.detalhe).font(.caption)
        }
        .foregroundColor(.white)
        .padding()
        .widgetURL(URL(string: "expediente://registrar?homeWidget"))
    }

    private func formatar(_ segundos: TimeInterval) -> String {
        let total = Int(segundos)
        return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }
}

@main
struct ExpedienteWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ExpedienteWidget", provider: Provedor()) { entrada in
            if #available(iOS 17.0, *) {
                VisaoExpediente(entrada: entrada)
                    .containerBackground(Color(red: 0.18, green: 0.37, blue: 0.55), for: .widget)
            } else {
                VisaoExpediente(entrada: entrada)
                    .background(Color(red: 0.18, green: 0.37, blue: 0.55))
            }
        }
        .configurationDisplayName("Expediente")
        .description("Cronômetro da jornada e atalho para registrar o ponto.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
