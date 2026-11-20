// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Copy for the shortcut field that also offers a trackpad tap.
struct TrackpadTapStrings {
    let emptyBox: String
    let unused: String
    let three: String
    let four: String
    let five: String
    let inUseFormat: String
    let footnote: String
    let accessibilityCaption: String

    func title(for gesture: TrackpadTapGesture) -> String {
        switch gesture {
        case .three: return three
        case .four: return four
        case .five: return five
        }
    }

    static func localized(_ language: AppLanguage) -> TrackpadTapStrings {
        switch language {
        case .enUS: return .enUS
        case .ptBR: return .ptBR
        case .tr: return .tr
        case .ru: return .ru
        case .es: return .es
        case .sk: return .sk
        case .de: return .de
        case .fr: return .fr
        case .it: return .it
        case .ja: return .ja
        case .ko: return .ko
        case .zhHans: return .zhHans
        case .zhTW: return .zhTW
        case .zhHK: return .zhHK
        case .uk: return .uk
        }
    }

    static let enUS = TrackpadTapStrings(
        emptyBox: "Trackpad/shortcut",
        unused: "None",
        three: "Three-finger tap",
        four: "Four-finger tap",
        five: "Five-finger tap",
        inUseFormat: "%@ is using this",
        footnote: "Only a short tap with almost no movement and this exact number of fingers triggers it. A swipe or a long press does not. Trackpad gestures in System Settings stay as they are. If the system also uses this tap, both happen.",
        accessibilityCaption: "This tap needs Accessibility. Until it is allowed, the tap does not trigger. The shortcut field still works."
    )

    static let ptBR = TrackpadTapStrings(
        emptyBox: "Trackpad/atalho",
        unused: "Não usar",
        three: "Toque com três dedos",
        four: "Toque com quatro dedos",
        five: "Toque com cinco dedos",
        inUseFormat: "%@ já usa isto",
        footnote: "Só um toque breve, quase sem movimento e com exatamente este número de dedos, dispara. Um deslize ou um toque longo não disparam. Os gestos do trackpad nos Ajustes do Sistema continuam iguais. Se o sistema também usar este toque, os dois acontecem.",
        accessibilityCaption: "Este toque precisa de Acessibilidade. Sem permissão, o toque não dispara. O campo do atalho continua disponível."
    )

    static let tr = TrackpadTapStrings(
        emptyBox: "İzleme dörtgeni/kısayol",
        unused: "Kullanma",
        three: "Üç parmakla dokunma",
        four: "Dört parmakla dokunma",
        five: "Beş parmakla dokunma",
        inUseFormat: "%@ bunu kullanıyor",
        footnote: "Yalnızca neredeyse hiç hareket etmeyen, tam bu parmak sayısındaki kısa bir dokunuş tetikler. Kaydırma ve uzun basma tetiklemez. Sistem Ayarlarındaki izleme dörtgeni hareketleri değişmez. Sistem de bu dokunuşu kullanıyorsa ikisi de olur.",
        accessibilityCaption: "Bu dokunuş Erişilebilirlik ister. İzin verilmeden dokunuş tetiklenmez. Kısayol alanı kullanılmaya devam eder."
    )

    static let ru = TrackpadTapStrings(
        emptyBox: "Трекпад/сочетание",
        unused: "Не использовать",
        three: "Касание тремя пальцами",
        four: "Касание четырьмя пальцами",
        five: "Касание пятью пальцами",
        inUseFormat: "%@ уже использует",
        footnote: "Срабатывает только короткое касание почти без движения и ровно с этим числом пальцев. Смахивание и долгое нажатие не срабатывают. Жесты трекпада в системных настройках не меняются. Если система тоже использует это касание, произойдёт и то и другое.",
        accessibilityCaption: "Этому касанию нужен Универсальный доступ. Пока его нет, касание ничего не запускает. Поле сочетания клавиш работает как прежде."
    )

    static let es = TrackpadTapStrings(
        emptyBox: "Trackpad/atajo",
        unused: "No usar",
        three: "Toque con tres dedos",
        four: "Toque con cuatro dedos",
        five: "Toque con cinco dedos",
        inUseFormat: "%@ ya lo usa",
        footnote: "Solo un toque breve, casi sin movimiento y con exactamente este número de dedos, se activa. Un deslizamiento o una pulsación larga no lo hacen. Los gestos del trackpad en Ajustes del Sistema no cambian. Si el sistema también usa este toque, ocurren ambos.",
        accessibilityCaption: "Este toque necesita Accesibilidad. Sin permiso, el toque no se activa. El campo del atajo sigue disponible."
    )

    static let sk = TrackpadTapStrings(
        emptyBox: "Trackpad/skratka",
        unused: "Nepoužiť",
        three: "Ťuknutie tromi prstami",
        four: "Ťuknutie štyrmi prstami",
        five: "Ťuknutie piatimi prstami",
        inUseFormat: "%@ to už používa",
        footnote: "Spustí ho len krátke ťuknutie takmer bez pohybu a s presne týmto počtom prstov. Potiahnutie a dlhé stlačenie nie. Gestá trackpadu v systémových nastaveniach sa nemenia. Ak systém používa aj toto ťuknutie, stanú sa obe.",
        accessibilityCaption: "Toto ťuknutie potrebuje Zjednodušenie ovládania. Bez povolenia sa ťuknutie nespustí. Pole skratky funguje ďalej."
    )

    static let de = TrackpadTapStrings(
        emptyBox: "Trackpad/Tastaturkurzbefehl",
        unused: "Nicht verwenden",
        three: "Tippen mit drei Fingern",
        four: "Tippen mit vier Fingern",
        five: "Tippen mit fünf Fingern",
        inUseFormat: "%@ verwendet das",
        footnote: "Nur ein kurzes Tippen fast ohne Bewegung und mit genau dieser Fingerzahl löst aus. Wischen und langes Drücken tun es nicht. Die Trackpad-Gesten in den Systemeinstellungen bleiben. Nutzt das System dasselbe Tippen, passiert beides.",
        accessibilityCaption: "Dieses Tippen braucht Bedienungshilfen. Ohne Erlaubnis löst das Tippen nicht aus. Das Kurzbefehlsfeld bleibt nutzbar."
    )

    static let fr = TrackpadTapStrings(
        emptyBox: "Pavé/raccourci",
        unused: "Ne pas utiliser",
        three: "Toucher à trois doigts",
        four: "Toucher à quatre doigts",
        five: "Toucher à cinq doigts",
        inUseFormat: "%@ l’utilise",
        footnote: "Seul un toucher bref, presque sans mouvement et avec exactement ce nombre de doigts, déclenche l’action. Un glissement ou un appui long ne le fait pas. Les gestes du pavé dans Réglages Système restent tels quels. Si le système utilise aussi ce toucher, les deux se produisent.",
        accessibilityCaption: "Ce toucher a besoin d’Accessibilité. Sans autorisation, le toucher ne déclenche rien. Le champ du raccourci reste utilisable."
    )

    static let it = TrackpadTapStrings(
        emptyBox: "Trackpad/scorciatoia",
        unused: "Non usare",
        three: "Tocco con tre dita",
        four: "Tocco con quattro dita",
        five: "Tocco con cinque dita",
        inUseFormat: "%@ lo sta usando",
        footnote: "Solo un tocco breve, quasi senza movimento e con esattamente questo numero di dita, si attiva. Uno scorrimento o una pressione lunga no. I gesti del trackpad in Impostazioni di Sistema restano invariati. Se anche il sistema usa questo tocco, avvengono entrambi.",
        accessibilityCaption: "Questo tocco richiede Accessibilità. Senza permesso, il tocco non si attiva. Il campo della scorciatoia resta utilizzabile."
    )

    static let ja = TrackpadTapStrings(
        emptyBox: "トラックパッド/ショートカット",
        unused: "使わない",
        three: "3本指でタップ",
        four: "4本指でタップ",
        five: "5本指でタップ",
        inUseFormat: "%@が使用中",
        footnote: "ほとんど動かさず、指の本数がちょうど合う短いタップだけが動作します。スワイプと長押しは動作しません。システム設定のトラックパッドジェスチャはそのままです。システムも同じタップを使う場合は、両方が起きます。",
        accessibilityCaption: "このタップにはアクセシビリティが必要です。許可されるまでタップは動作しません。ショートカット欄はそのまま使えます。"
    )

    static let ko = TrackpadTapStrings(
        emptyBox: "트랙패드/단축키",
        unused: "사용 안 함",
        three: "세 손가락 탭",
        four: "네 손가락 탭",
        five: "다섯 손가락 탭",
        inUseFormat: "%@에서 사용 중",
        footnote: "거의 움직이지 않고 손가락 수가 정확히 맞는 짧은 탭만 동작합니다. 쓸기와 길게 누르기는 동작하지 않습니다. 시스템 설정의 트랙패드 제스처는 바꾸지 않습니다. 시스템도 이 탭을 쓰면 둘 다 일어납니다.",
        accessibilityCaption: "이 탭에는 손쉬운 사용이 필요합니다. 허용하기 전에는 탭이 동작하지 않습니다. 단축키 칸은 그대로 쓸 수 있습니다."
    )

    static let zhHans = TrackpadTapStrings(
        emptyBox: "触控/快捷键",
        unused: "不使用",
        three: "三指轻点",
        four: "四指轻点",
        five: "五指轻点",
        inUseFormat: "%@正在使用",
        footnote: "只有短促、几乎不移动、指数量正好的轻点会触发。滑动和长按不会。系统设置里的触控板手势不改。若系统也使用这个轻点，两边都会发生。",
        accessibilityCaption: "这个轻点需要辅助功能。未允许时，轻点不会触发。快捷键框照常可用。"
    )

    static let zhTW = TrackpadTapStrings(
        emptyBox: "觸控/快速鍵",
        unused: "不使用",
        three: "三指輕點",
        four: "四指輕點",
        five: "五指輕點",
        inUseFormat: "%@正在使用",
        footnote: "只有短促、幾乎不移動、指數剛好的輕點會觸發。滑動和長按不會。系統設定裡的觸控板手勢不改。若系統也使用這個輕點，兩邊都會發生。",
        accessibilityCaption: "這個輕點需要輔助使用。未允許時，輕點不會觸發。快速鍵框照常可用。"
    )

    static let zhHK = TrackpadTapStrings(
        emptyBox: "觸控/捷徑",
        unused: "不使用",
        three: "三指輕點",
        four: "四指輕點",
        five: "五指輕點",
        inUseFormat: "%@正在使用",
        footnote: "只有短促、幾乎不移動、指數剛好的輕點會觸發。滑動和長按不會。系統設定裡的觸控板手勢不改。若系統也使用這個輕點，兩邊都會發生。",
        accessibilityCaption: "這個輕點需要輔助功能。未允許時，輕點不會觸發。捷徑框照常可用。"
    )

    static let uk = TrackpadTapStrings(
        emptyBox: "Трекпад/скорочення",
        unused: "Не використовувати",
        three: "Дотик трьома пальцями",
        four: "Дотик чотирма пальцями",
        five: "Дотик п’ятьма пальцями",
        inUseFormat: "%@ уже використовує",
        footnote: "Спрацьовує лише короткий дотик майже без руху і рівно з цією кількістю пальців. Проведення і довге натискання не спрацьовують. Жести трекпада в параметрах системи не змінюються. Якщо система теж використовує цей дотик, станеться і те, і те.",
        accessibilityCaption: "Цьому дотику потрібен Універсальний доступ. Поки його немає, дотик нічого не запускає. Поле скорочення працює як і раніше."
    )
}
