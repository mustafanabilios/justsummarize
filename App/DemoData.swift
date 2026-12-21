import Core
import Foundation
import SwiftData

/// Invented content for UI tests and screenshots. No personal data.
@MainActor
enum DemoData {
    /// Adds whichever samples are missing, spread over several days.
    static func seed(in context: ModelContext) {
        let existing = Set(((try? context.fetch(FetchDescriptor<Summary>())) ?? []).map(\.title))
        let arabic = Locale.current.language.languageCode?.identifier == "ar"
        let code = arabic ? "ar" : "en"
        let samples: [(SourceKind, String, Int)] = arabic
            ? [(.pdf, "دليل النوم الصحي للطلاب", 8), (.youtube, "محاضرة: كيف نتعلم", 6), (.article, SampleContent.article(languageCode: "ar").title, 7)]
            : [(.pdf, "A student guide to healthy sleep", 8), (.youtube, "Lecture: how we learn", 6), (.article, SampleContent.article(languageCode: "en").title, 7)]
        let hoursAgo: [Double] = [9 * 24, 26, 1]
        for (index, sample) in samples.enumerated() where !existing.contains(sample.1) {
            var result = SampleContent.result(languageCode: code)
            result.worthScore = sample.2
            let document = IngestedDocument(kind: sample.0, title: sample.1, text: SampleContent.article(languageCode: code).text)
            let summary = SummaryStore.insert(document: document, result: result, options: SummaryOptions(), languageCode: code,
                                              engine: .onDevice, createdAt: Date().addingTimeInterval(-hoursAgo[index] * 3600),
                                              in: context)
            SummaryStore.setTags(Array(result.keyTerms.prefix(1)), on: summary, in: context)
        }
    }
}

extension DemoData {
    /// A finished Triage of an invented reading pile, for the App Store screenshot. Each row is
    /// a real saved summary, so tapping one opens it.
    static func triage(in context: ModelContext) -> TriageSession {
        let language = Locale.current.language.languageCode?.identifier ?? "en"
        let code = ["ar", "es", "fr", "de", "pt"].contains(language) ? language : "en"
        let pile = triagePiles[code] ?? triagePiles["en"]!
        var items: [TriageSession.Item] = []
        for (index, entry) in pile.enumerated() {
            var result = SampleContent.result(languageCode: code == "ar" ? "ar" : "en")
            result.goldenLine = entry.line
            result.worthScore = entry.score
            let url = URL(string: "https://\(entry.host)/\(index + 1)")!
            let document = IngestedDocument(kind: entry.host.contains("youtube") ? .youtube : .article, title: entry.title,
                                            text: SampleContent.article(languageCode: code == "ar" ? "ar" : "en").text, url: url)
            let summary = SummaryStore.insert(document: document, result: result, options: TriageSession.options,
                                              languageCode: code, engine: .onDevice, in: context)
            var item = TriageSession.Item(url: url)
            item.state = .done(.init(summaryID: summary.id, title: entry.title, goldenLine: entry.line,
                                     score: entry.score, sourceMinutes: entry.minutes))
            items.append(item)
        }
        return TriageSession(items: items)
    }

    private struct PileEntry {
        let host: String, title: String, line: String, score: Int, minutes: Double
    }

    private static let triagePiles: [String: [PileEntry]] = [
        "en": [
            .init(host: "fieldnotes.blog", title: "The 20-minute rule for deep work", line: "Protect one 20-minute block before email, and the rest of the day follows.", score: 9, minutes: 14),
            .init(host: "youtube.com", title: "How memory really works", line: "Recall beats rereading: test yourself the day after you learn.", score: 8, minutes: 22),
            .init(host: "dailytech.news", title: "Ten apps to try this week", line: "A roundup of small updates you can safely ignore.", score: 3, minutes: 9),
            .init(host: "healthdesk.org", title: "Sleep, caffeine and focus", line: "Stop caffeine eight hours before bed to keep deep sleep intact.", score: 6, minutes: 11),
            .init(host: "marketwire.io", title: "What the new rate cut means", line: "Little changes for savers this year; mortgages move first.", score: 5, minutes: 8),
            .init(host: "viralpage.co", title: "You won’t believe this desk setup", line: "A tour of one desk. Nothing here you can use.", score: 2, minutes: 6),
        ],
        "ar": [
            .init(host: "fieldnotes.blog", title: "قاعدة العشرين دقيقة للتركيز العميق", line: "احجز عشرين دقيقة قبل البريد، وسيتبعها بقية اليوم.", score: 9, minutes: 14),
            .init(host: "youtube.com", title: "كيف تعمل الذاكرة فعلًا", line: "الاسترجاع أقوى من إعادة القراءة: اختبر نفسك في اليوم التالي.", score: 8, minutes: 22),
            .init(host: "dailytech.news", title: "عشرة تطبيقات لتجربتها هذا الأسبوع", line: "جولة على تحديثات صغيرة يمكنك تجاهلها بأمان.", score: 3, minutes: 9),
            .init(host: "healthdesk.org", title: "النوم والكافيين والتركيز", line: "أوقف الكافيين قبل النوم بثماني ساعات لتحافظ على النوم العميق.", score: 6, minutes: 11),
            .init(host: "marketwire.io", title: "ماذا يعني خفض الفائدة الجديد", line: "تغيير بسيط للمدّخرين هذا العام، والقروض العقارية أول من يتأثر.", score: 5, minutes: 8),
            .init(host: "viralpage.co", title: "لن تصدق هذا المكتب", line: "جولة في مكتب واحد، ولا شيء فيها يفيدك.", score: 2, minutes: 6),
        ],
        "es": [
            .init(host: "fieldnotes.blog", title: "La regla de los 20 minutos", line: "Protege 20 minutos antes del correo y el resto del día te sigue.", score: 9, minutes: 14),
            .init(host: "youtube.com", title: "Cómo funciona de verdad la memoria", line: "Recordar gana a releer: ponte a prueba al día siguiente.", score: 8, minutes: 22),
            .init(host: "dailytech.news", title: "Diez apps para probar esta semana", line: "Un repaso de pequeñas novedades que puedes ignorar.", score: 3, minutes: 9),
            .init(host: "healthdesk.org", title: "Sueño, cafeína y concentración", line: "Deja la cafeína ocho horas antes de dormir.", score: 6, minutes: 11),
            .init(host: "marketwire.io", title: "Qué significa la bajada de tipos", line: "Poco cambia para el ahorro este año; las hipotecas, primero.", score: 5, minutes: 8),
            .init(host: "viralpage.co", title: "No creerás este escritorio", line: "Un recorrido por un escritorio. Nada que puedas usar.", score: 2, minutes: 6),
        ],
        "fr": [
            .init(host: "fieldnotes.blog", title: "La règle des 20 minutes", line: "Protégez 20 minutes avant les e-mails, le reste de la journée suit.", score: 9, minutes: 14),
            .init(host: "youtube.com", title: "Comment fonctionne vraiment la mémoire", line: "Se tester bat relire : faites-le le lendemain.", score: 8, minutes: 22),
            .init(host: "dailytech.news", title: "Dix apps à tester cette semaine", line: "Un tour de petites nouveautés que vous pouvez ignorer.", score: 3, minutes: 9),
            .init(host: "healthdesk.org", title: "Sommeil, caféine et concentration", line: "Arrêtez la caféine huit heures avant le coucher.", score: 6, minutes: 11),
            .init(host: "marketwire.io", title: "Ce que change la baisse des taux", line: "Peu de changements pour l’épargne cette année ; les prêts d’abord.", score: 5, minutes: 8),
            .init(host: "viralpage.co", title: "Vous n’allez pas croire ce bureau", line: "La visite d’un bureau. Rien d’utile pour vous.", score: 2, minutes: 6),
        ],
        "de": [
            .init(host: "fieldnotes.blog", title: "Die 20-Minuten-Regel", line: "Schütze 20 Minuten vor den Mails, der Rest des Tages folgt.", score: 9, minutes: 14),
            .init(host: "youtube.com", title: "Wie Erinnerung wirklich funktioniert", line: "Abfragen schlägt Nochmal-Lesen: teste dich am nächsten Tag.", score: 8, minutes: 22),
            .init(host: "dailytech.news", title: "Zehn Apps für diese Woche", line: "Kleine Neuerungen, die du getrost ignorieren kannst.", score: 3, minutes: 9),
            .init(host: "healthdesk.org", title: "Schlaf, Koffein und Fokus", line: "Acht Stunden vor dem Schlafen kein Koffein mehr.", score: 6, minutes: 11),
            .init(host: "marketwire.io", title: "Was die Zinssenkung bedeutet", line: "Für Sparer ändert sich wenig; Kredite reagieren zuerst.", score: 5, minutes: 8),
            .init(host: "viralpage.co", title: "Dieser Schreibtisch ist unglaublich", line: "Die Tour durch einen Schreibtisch. Nichts für dich dabei.", score: 2, minutes: 6),
        ],
        "pt": [
            .init(host: "fieldnotes.blog", title: "A regra dos 20 minutos", line: "Proteja 20 minutos antes do e-mail e o resto do dia acompanha.", score: 9, minutes: 14),
            .init(host: "youtube.com", title: "Como a memória funciona de verdade", line: "Lembrar vence reler: teste-se no dia seguinte.", score: 8, minutes: 22),
            .init(host: "dailytech.news", title: "Dez apps para testar nesta semana", line: "Um giro por novidades pequenas que dá para ignorar.", score: 3, minutes: 9),
            .init(host: "healthdesk.org", title: "Sono, cafeína e foco", line: "Pare a cafeína oito horas antes de dormir.", score: 6, minutes: 11),
            .init(host: "marketwire.io", title: "O que muda com o corte de juros", line: "Pouco muda para quem poupa; os financiamentos mudam primeiro.", score: 5, minutes: 8),
            .init(host: "viralpage.co", title: "Você não vai acreditar nesta mesa", line: "Um tour por uma mesa. Nada que você possa usar.", score: 2, minutes: 6),
        ],
    ]
}
