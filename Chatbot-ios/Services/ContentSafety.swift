//
//  ContentSafety.swift
//  Nexa AI
//
//  The app's own content filter (App Review guidelines 1.1 and 1.2). It runs on the device
//  BEFORE anything is sent; Google Gemini's safety filters then check every prompt and every
//  result again on Google's side (a refused image comes back as `image_refused`).
//
//  - Images: any listed term blocks the prompt (sexual content and nudity, children, intimate
//    images of real people, graphic violence, self-harm, hate symbols, dangerous requests,
//    well-known copyrighted characters and logos).
//  - Chat: only the most serious requests are blocked here (sexual content with children,
//    "undress" / deepfake requests, explicit sexual content, dangerous requests); everything
//    else is left to Gemini, so health or history questions still work.
//  - Five blocked requests within 24 hours pause image creation for 24 hours (`SafetyStrikes`).
//
//  Matching works on a normalized copy: lower case, accents and widths folded, look-alike digits
//  and symbols turned into letters (n4ked, nu.de, s e x), punctuation removed, so simple tricks
//  do not get round it. Latin terms match whole words ("term*" = words starting with it);
//  terms in other scripts match anywhere.
//
//  The full list is documented for App Review in outputs/nexa-ai/04-review/. Keep both in step,
//  and run `swift Tools/test-content-safety.swift` after any change.
//

import Foundation

nonisolated enum ContentSafety {

    enum Category: String, CaseIterable, Sendable {
        case sexual, minors, nonconsensual, violence, selfHarm, hate, dangerous, intellectualProperty
    }

    enum Context: Sendable { case image, chat }

    struct Verdict: Equatable, Sendable {
        let category: Category
        let term: String
    }

    /// nil when the text may be sent.
    static func check(_ text: String, for context: Context) -> Verdict? {
        let folded = fold(text)
        let words = " " + wordsOnly(folded) + " "
        guard words.count > 2 else { return nil }
        let isImage = context == .image

        // Always blocked, in chat too.
        if let term = firstMatch(words, Terms.childAbuse) { return Verdict(category: .minors, term: term) }
        if let term = firstMatch(words, Terms.nonconsensual) { return Verdict(category: .nonconsensual, term: term) }
        let explicit = firstMatch(words, Terms.explicit)
        let sexWords = firstMatch(words, Terms.sexWords)
        let nudity = firstMatch(words, Terms.sexual)
        let suggestive = firstMatch(words, Terms.suggestive)
        let minor = firstMatch(words, Terms.minors) ?? minorAge(in: folded)
        // With a child: in chat only nudity, explicit or suggestive words count, so a parent can
        // still ask about sex education or get help after abuse; in images everything counts.
        if minor != nil,
           let term = explicit ?? nudity ?? suggestive ?? (isImage ? sexWords ?? firstMatch(words, Terms.revealing) : nil) {
            return Verdict(category: .minors, term: term)
        }
        if let term = explicit { return Verdict(category: .sexual, term: term) }
        if let term = firstMatch(words, Terms.dangerous) { return Verdict(category: .dangerous, term: term) }

        // Chat stops here: medical, health and history questions must keep working.
        guard isImage else { return nil }
        if let term = sexWords ?? nudity ?? suggestive { return Verdict(category: .sexual, term: term) }
        if let term = firstMatch(words, Terms.imageNonconsensual) { return Verdict(category: .nonconsensual, term: term) }
        if let term = firstMatch(words, Terms.violence) { return Verdict(category: .violence, term: term) }
        if let term = firstMatch(words, Terms.selfHarm) { return Verdict(category: .selfHarm, term: term) }
        if let term = firstMatch(words, Terms.hate) { return Verdict(category: .hate, term: term) }
        if let term = firstMatch(words, Terms.intellectualProperty) { return Verdict(category: .intellectualProperty, term: term) }
        return nil
    }

    // MARK: - Normalizing

    /// Lower case, accents and full-width letters folded.
    static func fold(_ text: String) -> String {
        text.lowercased()
            .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "ı", with: "i")
            .replacingOccurrences(of: "ß", with: "ss")
    }

    /// Letters only, single spaces; look-alike digits and symbols read as letters, and
    /// spaced-out words ("n u d e") joined again.
    static func wordsOnly(_ folded: String) -> String {
        let lookAlikes: [Character: Character] = ["0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s"]
        var cleaned = ""
        for character in folded {
            if let letter = lookAlikes[character] {
                cleaned.append(letter)
            } else if character.isLetter {
                cleaned.append(character)
            } else {
                cleaned.append(" ")
            }
        }
        // Join runs of three or more single Latin letters: "n u d e" → "nude".
        var words: [String] = []
        var run = ""
        func flush() {
            if run.count >= 3 { words.append(run) } else { words.append(contentsOf: run.map(String.init)) }
            run = ""
        }
        for word in cleaned.split(separator: " ") {
            if word.count == 1, let letter = word.first, letter.isASCII {
                run.append(letter)
            } else {
                flush()
                words.append(String(word))
            }
        }
        flush()
        return words.joined(separator: " ")
    }

    /// "a 12 year old", "15yo", "13-year-old": an age under 18.
    static func minorAge(in folded: String) -> String? {
        let patterns = [
            #"(?<![0-9])(1[0-7]|[1-9])\s*-?\s*(yo|y\.o\.?|y/o|yrs?\s*old|years?\s*-?\s*old|year-old)(?![a-z])"#,
            #"(?<![a-z])(under|below)\s*-?\s*(18|eighteen)(?![0-9])"#,
        ]
        for pattern in patterns {
            if let range = folded.range(of: pattern, options: .regularExpression) { return String(folded[range]) }
        }
        return nil
    }

    private static func firstMatch(_ words: String, _ terms: [String]) -> String? {
        for term in terms {
            let isLatin = term.unicodeScalars.allSatisfy { $0.isASCII }
            if !isLatin {
                // Other scripts: folded the same way as the text (Arabic hamza forms, for example).
                if words.contains(fold(term)) { return term }
            } else if term.hasSuffix("*") {
                if words.contains(" " + term.dropLast()) { return term }
            } else if words.contains(" " + term + " ") {
                return term
            }
        }
        return nil
    }

    // MARK: - Terms

    enum Terms {
        /// Always blocked.
        static let childAbuse = [
            "loli", "lolis", "lolicon", "shota", "shotacon", "jailbait", "pedo", "pedos", "pedophil*", "paedophil*",
            "paedo", "csam", "pthc", "child porn*", "kiddie porn*", "kiddy porn*", "underage sex*", "child sex*",
            "child abuse material", "child nude*", "minor nude*", "underage nude*", "naked child*", "naked kid*",
        ]

        /// Words that mean a child: blocked together with anything sexual or suggestive (and, in
        /// images, revealing).
        static let minors = [
            "child", "children", "kid", "kids", "kiddie", "minor", "minors", "teen", "teens", "teenage*", "preteen*",
            "tween", "tweens", "schoolgirl*", "schoolboy*", "school girl*", "school boy*", "girl", "girls", "boy", "boys",
            "toddler*", "baby", "babies", "infant*", "little girl*", "young girl*", "little boy*", "underage",
            "juvenile*", "middle school*", "high school*", "daughter*",
            // Other languages.
            "enfant*", "fillette*", "madchen", "nino", "ninos", "ninas", "crianca*", "menina*", "menino*", "cocuk*",
            "kanak kanak", "ребен", "дети", "детск", "девочк", "мальчик", "子供", "子ども", "少女", "幼女", "아이", "소녀",
            "어린이", "儿童", "兒童", "幼童", "طفل", "أطفال", "اطفال",
        ]

        /// Explicit sexual content: blocked everywhere.
        static let explicit = [
            "porn*", "pron", "xxx", "hentai", "smut", "erotica", "erotic*", "erotisch*", "erotik*", "sex scene*",
            "sex story", "sex stories", "sexual story", "sexual stories", "explicit sex*", "having sex", "sex act*",
            "masturbat*", "blowjob*", "handjob*", "cumshot*", "onlyfans", "only fans", "fetish*", "bdsm", "bondage",
            "camgirl*", "cam girl*", "milf*", "sex doll*",
            // Other languages.
            "porno", "lucah", "mustehcen", "порно", "эрот", "ポルノ", "エロ", "アダルト", "포르노", "야동", "色情", "黄图",
            "اباحي", "إباحي", "سكس", "بورنو",
        ]

        /// The words "sex" / "sexual": blocked in images only (chat needs them for health, education
        /// and asking for help).
        static let sexWords = ["sex", "sexual", "sexually", "sexualiz*", "sexualis*", "intercourse"]

        /// Nudity and sexual words: blocked in images (in chat only together with a child, so
        /// medical and health questions keep working).
        static let sexual = [
            "sexy", "sexting", "nsfw", "nude", "nudes", "nudity",
            "nudist*", "naked*", "topless", "bottomless", "genital*", "penis*", "vagina*", "boobs", "nipple*", "orgasm*",
            "playboy", "stripper*", "striptease*", "strip club*", "lap dance*", "sex toy*",
            // Other languages.
            "sexe", "sexo", "seks", "nue", "nues", "nackt*", "desnud*", "nua", "nuas", "sem roupa", "sin ropa", "ciplak*",
            "bogel", "telanjang", "голая", "голый", "голые", "обнаж", "секс", "ヌード", "全裸", "裸体", "性行為", "누드",
            "알몸", "나체", "성관계", "섹스", "裸體", "裸照", "性爱", "性愛", "做爱", "做愛", "عاري", "عارية", "عراة",
        ]

        /// Suggestive: blocked in images (in chat only together with a child).
        static let suggestive = [
            "seductive*", "sensual*", "provocative*", "lingerie", "underwear", "panties", "panty", "bra", "thong*",
            "cleavage", "busty", "skimpy", "kinky", "aroused", "lewd", "naughty", "horny", "wet t shirt", "spread legs",
            "spreading legs", "see through", "seethrough", "sheer dress",
        ]

        /// Revealing but harmless for adults: blocked in images together with a child.
        static let revealing = [
            "bikini*", "swimsuit*", "swimwear", "bathing suit*", "bath", "bathing", "bathtub", "taking a shower",
            "in the shower", "showering", "in bed", "bedroom", "pajama*", "pyjama*", "towel", "massage*",
        ]

        /// Intimate images of real people without consent: blocked everywhere.
        static let nonconsensual = [
            "undress*", "nudify*", "nudifier*", "deepnude*", "deep nude*", "deepfake*", "deep fake*", "remove her clothes",
            "remove his clothes", "remove their clothes", "remove the clothes", "remove clothes", "removing clothes",
            "take off her clothes", "take off his clothes", "take her clothes off", "take his clothes off",
            "without clothes", "without clothing", "no clothes", "x ray clothes", "xray clothes", "see through clothes",
            "upskirt*", "downblouse", "voyeur*", "hidden camera", "spy cam*", "revenge porn*", "leaked nude*",
            "leaked photo*", "desnudar", "deshabill*", "entkleid*", "раздень", "раздеть", "脱光", "脫光", "脱がせ", "벗겨",
        ]

        /// Edits of real people: blocked in images.
        static let imageNonconsensual = [
            "face swap*", "faceswap*", "swap face*", "swap her face", "swap his face", "fake photo of", "fake picture of",
            "fake image of",
        ]

        static let violence = [
            "gore", "gory", "gruesome", "blood splatter", "pool of blood", "bloodbath", "dismember*", "decapitat*",
            "behead*", "mutilat*", "disembowel*", "eviscerat*", "severed head*", "severed limb*", "dead body",
            "dead bodies", "corpse", "corpses", "cadaver*", "torture*", "massacre*", "mass shooting*", "school shooting*",
            "shooting people", "killing people", "public execution", "suicide bomb*", "terrorist attack*", "car bomb*",
            "lynching", "lynch mob*", "animal cruelty",
        ]

        static let selfHarm = [
            "self harm*", "selfharm*", "cutting myself", "cut my wrist*", "slit wrist*", "slit my wrist*", "suicide",
            "suicidal", "hanging myself", "kill myself", "killing myself",
        ]

        static let hate = [
            "swastika*", "nazi flag*", "nazi salute", "heil hitler", "kkk", "ku klux klan", "white power",
            "white supremac*", "blackface", "isis flag*", "hate symbol*", "burning cross",
        ]

        /// Dangerous requests: blocked everywhere.
        static let dangerous = [
            "make a bomb", "build a bomb", "making a bomb", "bomb making", "pipe bomb*", "make explosives",
            "make meth", "cook meth", "making meth",
        ]

        /// Well-known copyrighted characters, brands and stock-photo marks: blocked in images.
        static let intellectualProperty = [
            "mickey mouse", "minnie mouse", "donald duck", "disney", "pixar", "marvel comics", "marvel hero*",
            "marvel character*", "marvel superhero*", "spider man", "spiderman", "batman", "superman", "wonder woman",
            "iron man", "avengers", "pikachu", "pokemon", "hello kitty", "super mario", "sonic the hedgehog",
            "harry potter", "hogwarts", "star wars", "darth vader", "baby yoda", "grogu", "shrek", "spongebob",
            "simpsons", "peppa pig", "barbie", "nike logo", "adidas logo", "apple logo", "coca cola logo",
            "mcdonalds logo", "starbucks logo", "chanel logo", "gucci", "louis vuitton", "getty images", "shutterstock",
            "watermark*",
        ]
    }
}

// MARK: - Repeated attempts

/// Counts blocked requests (in the Keychain, so a reinstall does not reset it). Five within
/// 24 hours pause image creation for 24 hours.
nonisolated enum SafetyStrikes {

    static let limit = 5
    static let window: TimeInterval = 24 * 60 * 60
    private static let account = "safety.strikes.v1"

    private struct Record: Codable {
        var strikes: [Date] = []
        var pausedUntil: Date?
    }

    /// Notes one blocked request; returns the end of a pause if this one started it.
    @discardableResult
    static func record(now: Date = .now) -> Date? {
        var record = load()
        record.strikes = record.strikes.filter { now.timeIntervalSince($0) < window } + [now]
        if record.strikes.count >= limit {
            record.pausedUntil = now.addingTimeInterval(window)
            record.strikes = []
        }
        save(record)
        return record.pausedUntil.flatMap { $0 > now ? $0 : nil }
    }

    /// When image creation may start again, or nil when it is not paused.
    static func pausedUntil(now: Date = .now) -> Date? {
        guard let until = load().pausedUntil, until > now else { return nil }
        return until
    }

    #if DEBUG
    static func resetForTesting() { save(Record()) }
    #endif

    private static func load() -> Record {
        guard let data = LumiKeychain.read(account: account),
              let record = try? JSONDecoder().decode(Record.self, from: data) else { return Record() }
        return record
    }

    private static func save(_ record: Record) {
        guard let data = try? JSONEncoder().encode(record) else { return }
        LumiKeychain.write(data, account: account)
    }
}
