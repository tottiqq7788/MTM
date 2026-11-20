// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Copy for the screen-control section and the Dock popup limit. Cleaning and
/// the black cover share one feature, so they share this table.
struct ScreenControlStrings {
    let pageTitle: String
    let intro: String
    let cleaningTitle: String
    let cleaningCaption: String
    let blackoutTitle: String
    let blackoutCaption: String
    let blackoutNow: String
    let accessibilityCaption: String
    let dockTitle: String
    let dockHubDescription: String
    let dockToggle: String
    let dockOffCaption: String
    let dockNeedsAutohide: String
    let dockActiveCaption: String
    let dockAutohidePaused: String
    let dockFailed: String

    static func localized(_ language: AppLanguage) -> ScreenControlStrings {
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

    static let enUS = ScreenControlStrings(
        pageTitle: "Screen Control",
        intro: "Clean the screen, or cover the picture for a moment.",
        cleaningTitle: "Cleaning",
        cleaningCaption: "Lock the keyboard so you can wipe it.",
        blackoutTitle: "Black out",
        blackoutCaption: "Covers every display, including full-screen apps. The picture has no text. Clicking a cover closes only that one. Triggering it again covers every display once more, with one cover per display. A key or moving the pointer does not close a cover.",
        blackoutNow: "Black out now",
        accessibilityCaption: "This shortcut needs Accessibility. Until it is allowed, the keys do not black out the screen. The button above still works.",
        dockTitle: "Limit Dock popup",
        dockHubDescription: "Keeps the Dock from popping out when the pointer rests on a screen edge",
        dockToggle: "Don’t pop out when the pointer rests on a screen edge",
        dockOffCaption: "This works only while Automatically hide and show the Dock is on. Turning this on or off restarts the Dock once. While it is on, Dock Preview and clicking a Dock icon also stay hidden from the pointer.",
        dockNeedsAutohide: "First turn on Automatically hide and show the Dock in System Settings, Desktop & Dock.",
        dockActiveCaption: "Limiting. Quitting MTM restores the previous wait. The next launch limits again if this stays on. After an unexpected quit the wait can stay long until MTM opens and follows the switch.",
        dockAutohidePaused: "The Dock is not auto-hiding right now, so it stays visible. The limit starts again when auto-hide is turned back on.",
        dockFailed: "The Dock could not be changed. The switch is off."
    )

    static let ptBR = ScreenControlStrings(
        pageTitle: "Controle de tela",
        intro: "Limpe a tela ou cubra a imagem por um momento.",
        cleaningTitle: "Limpeza",
        cleaningCaption: "Trava o teclado para você poder limpá-lo.",
        blackoutTitle: "Escurecer",
        blackoutCaption: "Cobre cada tela, inclusive apps em tela cheia. A imagem não tem texto. Um clique numa cobertura fecha só essa. Acionar de novo cobre cada tela outra vez, uma cobertura por tela. Uma tecla ou mover o ponteiro não fecha.",
        blackoutNow: "Escurecer agora",
        accessibilityCaption: "Este atalho precisa de Acessibilidade. Sem permissão, as teclas não escurecem a tela. O botão acima continua funcionando.",
        dockTitle: "Limitar a aparição do Dock",
        dockHubDescription: "Não deixa o Dock aparecer quando o ponteiro fica na borda da tela",
        dockToggle: "Não aparecer quando o ponteiro ficar na borda da tela",
        dockOffCaption: "Só funciona com Ocultar e mostrar o Dock automaticamente ligado. Ligar ou desligar reinicia o Dock uma vez. Enquanto estiver ligado, a pré-visualização do Dock e o clique nos ícones também não são chamados pelo ponteiro.",
        dockNeedsAutohide: "Primeiro ative Ocultar e mostrar o Dock automaticamente em Ajustes do Sistema, Mesa e Dock.",
        dockActiveCaption: "Limitando. Ao sair do MTM, a espera anterior volta. Na próxima abertura, limita de novo se isto continuar ligado. Depois de uma saída inesperada, a espera pode continuar longa até o MTM abrir e seguir o interruptor.",
        dockAutohidePaused: "O Dock não está se ocultando agora, então continua visível. O limite volta quando a ocultação automática for ligada de novo.",
        dockFailed: "Não foi possível alterar o Dock. O interruptor foi desligado."
    )

    static let tr = ScreenControlStrings(
        pageTitle: "Ekran denetimi",
        intro: "Ekranı temizleyin veya görüntüyü bir süreliğine örtün.",
        cleaningTitle: "Temizlik",
        cleaningCaption: "Silebilmeniz için klavyeyi kilitler.",
        blackoutTitle: "Karart",
        blackoutCaption: "Tam ekran uygulamalar dahil her ekranı örter. Görüntüde yazı yoktur. Bir örtüye tıklamak yalnızca onu kapatır. Yeniden çalıştırmak her ekranı yine örter, ekran başına bir örtü. Bir tuş veya işaretçiyi oynatmak kapatmaz.",
        blackoutNow: "Şimdi karart",
        accessibilityCaption: "Bu kısayol Erişilebilirlik ister. İzin verilmeden tuşlar ekranı karartmaz. Yukarıdaki düğme çalışmaya devam eder.",
        dockTitle: "Dock’un belirmesini sınırla",
        dockHubDescription: "İşaretçi ekran kenarında dururken Dock’un belirmesini engeller",
        dockToggle: "İşaretçi ekran kenarında dururken belirme",
        dockOffCaption: "Yalnızca Dock’u otomatik olarak gizle ve göster açıkken çalışır. Açmak veya kapatmak Dock’u bir kez yeniden başlatır. Açıkken Dock önizlemesi ve Dock simgesine tıklama da işaretçiyle çağrılmaz.",
        dockNeedsAutohide: "Önce Sistem Ayarları, Masaüstü ve Dock içinde Dock’u otomatik olarak gizle ve göster seçeneğini açın.",
        dockActiveCaption: "Sınırlanıyor. MTM kapanınca önceki bekleme geri gelir. Sonraki açılışta anahtar açıksa yeniden sınırlar. Beklenmedik bir kapanıştan sonra bekleme, MTM açılıp anahtara uyana kadar uzun kalabilir.",
        dockAutohidePaused: "Dock şu an otomatik gizlenmiyor, bu yüzden görünür kalır. Otomatik gizleme yeniden açılınca sınır da sürer.",
        dockFailed: "Dock değiştirilemedi. Anahtar kapatıldı."
    )

    static let ru = ScreenControlStrings(
        pageTitle: "Управление экраном",
        intro: "Протрите экран или ненадолго закройте изображение.",
        cleaningTitle: "Очистка",
        cleaningCaption: "Блокирует клавиатуру, чтобы её можно было протереть.",
        blackoutTitle: "Затемнение",
        blackoutCaption: "Закрывает каждый экран, включая полноэкранные приложения. На изображении нет текста. Щелчок по одной шторе закрывает только её. Повторный запуск снова закрывает каждый экран, одна штора на экран. Клавиша или движение указателя не закрывают.",
        blackoutNow: "Затемнить сейчас",
        accessibilityCaption: "Этому ярлыку нужен Универсальный доступ. Пока его нет, клавиши не затемняют экран. Кнопка выше по-прежнему работает.",
        dockTitle: "Ограничить появление Dock",
        dockHubDescription: "Не даёт Dock появляться, когда указатель стоит у края экрана",
        dockToggle: "Не появляться, когда указатель стоит у края экрана",
        dockOffCaption: "Работает только при включённом «Автоматически скрывать и показывать Dock». Включение и выключение один раз перезапускают Dock. Пока ограничение включено, предпросмотр Dock и щелчок по значку тоже не вызываются указателем.",
        dockNeedsAutohide: "Сначала включите «Автоматически скрывать и показывать Dock» в Системных настройках, раздел «Рабочий стол и Dock».",
        dockActiveCaption: "Ограничение действует. При выходе из MTM вернётся прежняя задержка. При следующем запуске ограничение включится снова, если переключатель останется включён. После неожиданного выхода задержка может остаться длинной, пока MTM не откроется и не учтёт переключатель.",
        dockAutohidePaused: "Автоскрытие сейчас выключено, поэтому Dock остаётся на экране. Ограничение снова заработает, когда автоскрытие включат.",
        dockFailed: "Не удалось изменить Dock. Переключатель выключен."
    )

    static let es = ScreenControlStrings(
        pageTitle: "Control de pantalla",
        intro: "Limpia la pantalla o cubre la imagen un momento.",
        cleaningTitle: "Limpieza",
        cleaningCaption: "Bloquea el teclado para poder limpiarlo.",
        blackoutTitle: "Oscurecer",
        blackoutCaption: "Cubre cada pantalla, incluidas las apps a pantalla completa. La imagen no tiene texto. Un clic en una cubierta cierra solo esa. Volver a activarlo cubre cada pantalla de nuevo, una cubierta por pantalla. Una tecla o mover el puntero no cierra.",
        blackoutNow: "Oscurecer ahora",
        accessibilityCaption: "Este atajo necesita Accesibilidad. Sin permiso, las teclas no oscurecen la pantalla. El botón de arriba sigue funcionando.",
        dockTitle: "Limitar la aparición del Dock",
        dockHubDescription: "Evita que el Dock aparezca cuando el puntero se queda en el borde de la pantalla",
        dockToggle: "No aparecer cuando el puntero se queda en el borde",
        dockOffCaption: "Solo funciona con Ocultar y mostrar el Dock automáticamente activado. Activarlo o desactivarlo reinicia el Dock una vez. Mientras está activo, la previsualización del Dock y el clic en un icono tampoco los llama el puntero.",
        dockNeedsAutohide: "Primero activa Ocultar y mostrar el Dock automáticamente en Ajustes del Sistema, Escritorio y Dock.",
        dockActiveCaption: "Limitando. Al salir de MTM vuelve la espera anterior. En el siguiente inicio limita otra vez si esto sigue activado. Tras una salida inesperada, la espera puede seguir siendo larga hasta que MTM se abra y respete el interruptor.",
        dockAutohidePaused: "El Dock no se está ocultando ahora, así que sigue visible. El límite vuelve cuando se active de nuevo la ocultación automática.",
        dockFailed: "No se pudo cambiar el Dock. El interruptor está desactivado."
    )

    static let sk = ScreenControlStrings(
        pageTitle: "Ovládanie obrazovky",
        intro: "Vyčistite obrazovku alebo na chvíľu zakryte obraz.",
        cleaningTitle: "Čistenie",
        cleaningCaption: "Zamkne klávesnicu, aby sa dala utrieť.",
        blackoutTitle: "Stmavenie",
        blackoutCaption: "Zakryje každú obrazovku vrátane aplikácií na celú obrazovku. Na obraze nie je text. Kliknutie na jeden kryt zavrie len ten. Ďalšie spustenie znova zakryje každú obrazovku, jeden kryt na obrazovku. Kláves ani posun ukazovateľa ho nezavrie.",
        blackoutNow: "Stmaviť teraz",
        accessibilityCaption: "Táto skratka potrebuje Zjednodušenie ovládania. Bez povolenia klávesy obrazovku nestmavia. Tlačidlo vyššie stále funguje.",
        dockTitle: "Obmedziť vysunutie Docku",
        dockHubDescription: "Nedovolí Docku vysunúť sa, keď ukazovateľ stojí na okraji obrazovky",
        dockToggle: "Nevysúvať, keď ukazovateľ stojí na okraji",
        dockOffCaption: "Funguje len pri zapnutom Automaticky skryť a zobraziť Dock. Zapnutie alebo vypnutie raz reštartuje Dock. Kým je zapnuté, ani ukážka Docku a kliknutie na ikonu sa ukazovateľom nezavolajú.",
        dockNeedsAutohide: "Najprv zapnite Automaticky skryť a zobraziť Dock v Systémových nastaveniach, Pracovná plocha a Dock.",
        dockActiveCaption: "Obmedzenie je zapnuté. Po ukončení MTM sa vráti pôvodné čakanie. Pri ďalšom spustení sa obmedzenie zapne znova, ak prepínač zostane zapnutý. Po neočakávanom ukončení môže čakanie zostať dlhé, kým sa MTM neotvorí a neriadi prepínačom.",
        dockAutohidePaused: "Dock sa teraz automaticky neskrýva, takže zostáva viditeľný. Obmedzenie sa obnoví, keď sa automatické skrývanie znova zapne.",
        dockFailed: "Dock sa nepodarilo zmeniť. Prepínač je vypnutý."
    )

    static let de = ScreenControlStrings(
        pageTitle: "Bildschirmsteuerung",
        intro: "Reinige den Bildschirm oder decke das Bild kurz ab.",
        cleaningTitle: "Reinigung",
        cleaningCaption: "Sperrt die Tastatur, damit du sie abwischen kannst.",
        blackoutTitle: "Abdunkeln",
        blackoutCaption: "Deckt jeden Bildschirm ab, auch Apps im Vollbild. Auf dem Bild steht kein Text. Ein Klick auf eine Abdeckung schließt nur diese. Erneutes Auslösen deckt jeden Bildschirm wieder ab, eine Abdeckung pro Bildschirm. Eine Taste oder das Bewegen des Zeigers schließt sie nicht.",
        blackoutNow: "Jetzt abdunkeln",
        accessibilityCaption: "Dieser Kurzbefehl braucht Bedienungshilfen. Ohne Erlaubnis dunkeln die Tasten den Bildschirm nicht ab. Der Knopf darüber funktioniert weiter.",
        dockTitle: "Dock-Einblenden begrenzen",
        dockHubDescription: "Verhindert, dass das Dock erscheint, wenn der Zeiger am Bildschirmrand ruht",
        dockToggle: "Nicht einblenden, wenn der Zeiger am Rand ruht",
        dockOffCaption: "Wirkt nur, wenn „Dock automatisch ein- und ausblenden“ an ist. Ein- oder Ausschalten startet das Dock einmal neu. Solange es an ist, holen auch die Dock-Vorschau und ein Klick auf ein Dock-Symbol das Dock nicht mit dem Zeiger hervor.",
        dockNeedsAutohide: "Schalte zuerst „Dock automatisch ein- und ausblenden“ in den Systemeinstellungen unter Schreibtisch & Dock ein.",
        dockActiveCaption: "Begrenzung ist an. Beim Beenden von MTM kehrt die bisherige Wartezeit zurück. Beim nächsten Start wird wieder begrenzt, wenn der Schalter an bleibt. Nach einem unerwarteten Beenden kann die Wartezeit lang bleiben, bis MTM öffnet und dem Schalter folgt.",
        dockAutohidePaused: "Das Dock blendet sich gerade nicht automatisch aus und bleibt sichtbar. Die Begrenzung gilt wieder, sobald das automatische Ausblenden an ist.",
        dockFailed: "Das Dock ließ sich nicht ändern. Der Schalter ist aus."
    )

    static let fr = ScreenControlStrings(
        pageTitle: "Contrôle de l’écran",
        intro: "Nettoyez l’écran, ou couvrez l’image un instant.",
        cleaningTitle: "Nettoyage",
        cleaningCaption: "Verrouille le clavier pour pouvoir l’essuyer.",
        blackoutTitle: "Assombrir",
        blackoutCaption: "Couvre chaque écran, y compris les apps en plein écran. L’image ne contient pas de texte. Un clic sur un cache ne ferme que celui-là. Un nouvel appel recouvre chaque écran, un seul cache par écran. Une touche ou le déplacement du pointeur ne ferme rien.",
        blackoutNow: "Assombrir maintenant",
        accessibilityCaption: "Ce raccourci a besoin de l’accessibilité. Sans autorisation, les touches n’assombrissent pas l’écran. Le bouton au-dessus reste utilisable.",
        dockTitle: "Limiter l’apparition du Dock",
        dockHubDescription: "Empêche le Dock d’apparaître quand le pointeur reste au bord de l’écran",
        dockToggle: "Ne pas apparaître quand le pointeur reste au bord",
        dockOffCaption: "Ne fonctionne que si «\u{00A0}Masquer et afficher automatiquement le Dock\u{00A0}» est activé. L’activer ou le désactiver relance le Dock une fois. Une fois activé, l’aperçu du Dock et le clic sur une icône ne sont plus appelés par le pointeur.",
        dockNeedsAutohide: "Activez d’abord «\u{00A0}Masquer et afficher automatiquement le Dock\u{00A0}» dans Réglages Système, Bureau et Dock.",
        dockActiveCaption: "Limitation en cours. En quittant MTM, l’attente précédente revient. Au prochain lancement, elle revient si le réglage reste ouvert. Après une fermeture inattendue, l’attente peut rester longue jusqu’à ce que MTM s’ouvre et suive le réglage.",
        dockAutohidePaused: "Le Dock ne se masque pas tout seul pour le moment, il reste donc visible. La limitation reprend quand le masquage automatique est rouvert.",
        dockFailed: "Le Dock n’a pas pu être modifié. Le réglage est désactivé."
    )

    static let it = ScreenControlStrings(
        pageTitle: "Controllo schermo",
        intro: "Pulisci lo schermo, o copri l’immagine per un momento.",
        cleaningTitle: "Pulizia",
        cleaningCaption: "Blocca la tastiera così puoi pulirla.",
        blackoutTitle: "Oscura",
        blackoutCaption: "Copre ogni schermo, anche le app a tutto schermo. Nell’immagine non c’è testo. Un clic su una copertura chiude solo quella. Un nuovo avvio ricopre ogni schermo, una sola copertura per schermo. Un tasto o lo spostamento del puntatore non chiude.",
        blackoutNow: "Oscura ora",
        accessibilityCaption: "Questa abbreviazione richiede Accessibilità. Senza permesso i tasti non oscurano lo schermo. Il pulsante sopra funziona ancora.",
        dockTitle: "Limita la comparsa del Dock",
        dockHubDescription: "Impedisce al Dock di comparire quando il puntatore resta sul bordo dello schermo",
        dockToggle: "Non comparire quando il puntatore resta sul bordo",
        dockOffCaption: "Funziona solo con Nascondi e mostra automaticamente il Dock attivo. Attivarlo o disattivarlo riavvia il Dock una volta. Mentre è attivo, anche l’anteprima del Dock e il clic su un’icona non vengono richiamati dal puntatore.",
        dockNeedsAutohide: "Attiva prima Nascondi e mostra automaticamente il Dock in Impostazioni di Sistema, Scrivania e Dock.",
        dockActiveCaption: "Limitazione attiva. Uscendo da MTM torna l’attesa precedente. All’avvio successivo limita di nuovo se l’interruttore resta acceso. Dopo un’uscita imprevista l’attesa può restare lunga finché MTM non si apre e segue l’interruttore.",
        dockAutohidePaused: "Il Dock ora non si nasconde da solo, quindi resta visibile. Il limite riprende quando il nascondimento automatico viene riattivato.",
        dockFailed: "Non è stato possibile modificare il Dock. L’interruttore è spento."
    )

    static let ja = ScreenControlStrings(
        pageTitle: "画面コントロール",
        intro: "画面を拭くか、映像を一時的に覆います。",
        cleaningTitle: "クリーニング",
        cleaningCaption: "拭けるようにキーボードをロックします。",
        blackoutTitle: "一時的に画面を隠す",
        blackoutCaption: "フルスクリーンのアプリを含め、すべての画面を覆います。画面に文字はありません。カバーをクリックすると、その画面だけ戻ります。もう一度実行すると、すべての画面を再び覆います。画面につき一枚です。キーやポインタの移動では戻りません。",
        blackoutNow: "今すぐ隠す",
        accessibilityCaption: "このショートカットにはアクセシビリティが必要です。許可されるまで、キーでは画面は隠れません。上のボタンは使えます。",
        dockTitle: "Dock の表示を制限",
        dockHubDescription: "ポインタが画面の端で止まっても Dock を出さない",
        dockToggle: "ポインタが画面の端で止まっても出さない",
        dockOffCaption: "「Dock を自動的に表示/非表示」がオンのときだけ働きます。オンまたはオフにすると Dock が一度再起動します。オンのあいだは、Dock プレビューや Dock アイコンのクリックもポインタでは呼び出せません。",
        dockNeedsAutohide: "まず「システム設定」の「デスクトップと Dock」で「Dock を自動的に表示/非表示」をオンにしてください。",
        dockActiveCaption: "制限中です。MTM を終了すると、以前の待ち時間に戻ります。次の起動時もオンなら、再び制限します。予期せず終了したあとは、MTM を開いてスイッチに従うまで待ち時間が長いままになることがあります。",
        dockAutohidePaused: "いまは自動的に隠れていないため、Dock は表示されたままです。自動的に隠すを再びオンにすると、この制限も効きます。",
        dockFailed: "Dock を変更できませんでした。スイッチはオフになりました。"
    )

    static let ko = ScreenControlStrings(
        pageTitle: "화면 제어",
        intro: "화면을 닦거나, 잠시 화면을 가립니다.",
        cleaningTitle: "청소",
        cleaningCaption: "닦을 수 있도록 키보드를 잠급니다.",
        blackoutTitle: "임시로 가리기",
        blackoutCaption: "전체 화면 앱을 포함해 모든 화면을 가립니다. 화면에는 글자가 없습니다. 가림막을 클릭하면 그 화면만 돌아옵니다. 다시 실행하면 모든 화면을 다시 덮으며, 화면마다 한 장입니다. 키를 누르거나 포인터만 움직여서는 돌아오지 않습니다.",
        blackoutNow: "지금 가리기",
        accessibilityCaption: "이 단축키에는 손쉬운 사용이 필요합니다. 허용되기 전에는 키로 화면이 가려지지 않습니다. 위의 버튼은 그대로 쓸 수 있습니다.",
        dockTitle: "Dock 나타나기 제한",
        dockHubDescription: "포인터가 화면 가장자리에 머물러도 Dock이 나오지 않게 합니다",
        dockToggle: "포인터가 화면 가장자리에 머물 때 나오지 않기",
        dockOffCaption: "Dock 자동으로 가리기 및 표시가 켜져 있을 때만 적용됩니다. 켜거나 끄면 Dock이 한 번 다시 시작됩니다. 켜 둔 동안에는 Dock 미리보기와 Dock 아이콘 클릭도 포인터로 불러낼 수 없습니다.",
        dockNeedsAutohide: "먼저 시스템 설정의 데스크탑 및 Dock에서 Dock 자동으로 가리기 및 표시를 켜십시오.",
        dockActiveCaption: "제한 중입니다. MTM을 종료하면 이전 대기 시간으로 돌아갑니다. 다음 실행 때도 켜져 있으면 다시 제한합니다. 예기치 않게 종료되면 MTM이 열려 스위치를 따르기까지 대기 시간이 길게 남을 수 있습니다.",
        dockAutohidePaused: "지금은 자동으로 숨기지 않아 Dock이 계속 보입니다. 자동 가리기를 다시 켜면 이 제한도 다시 적용됩니다.",
        dockFailed: "Dock을 바꾸지 못했습니다. 스위치는 꺼졌습니다."
    )

    static let zhHans = ScreenControlStrings(
        pageTitle: "屏幕控制",
        intro: "清洁屏幕，或暂时把画面盖住。",
        cleaningTitle: "清洁",
        cleaningCaption: "锁定键盘，便于擦拭。",
        blackoutTitle: "临时黑屏",
        blackoutCaption: "盖住每一块屏幕，包括全屏应用。画面上没有字。点一块盖板只关掉那一块。再触发一次会把每块屏幕重新盖上，一块屏幕只有一层。按键和移动鼠标都不会关掉盖板。",
        blackoutNow: "现在黑屏",
        accessibilityCaption: "这个快捷键需要辅助功能。未允许时，按键不会黑屏，上面的按钮仍然可用。",
        dockTitle: "限制程序坞弹出",
        dockHubDescription: "鼠标停在屏幕边缘时不让程序坞弹出来",
        dockToggle: "鼠标停在屏幕边缘时不弹出",
        dockOffCaption: "只在系统已开启「自动隐藏和显示程序坞」时生效。打开或关闭时，程序坞会重新启动一次。打开之后，程序坞预览和点按程序坞图标也不会被鼠标叫出来。",
        dockNeedsAutohide: "请先在「系统设置 → 桌面与程序坞」打开「自动隐藏和显示程序坞」。",
        dockActiveCaption: "正在限制。退出 MTM 后会恢复原来的等待时间；下次启动若仍开着，会再限制。意外退出后，等待时间可能还是很长，再次打开 MTM 会按开关恢复或重新限制。",
        dockAutohidePaused: "系统目前没有自动隐藏，程序坞会一直显示。重新打开自动隐藏后，这里的限制会再生效。",
        dockFailed: "没能改好程序坞，开关已关闭。"
    )

    static let zhTW = ScreenControlStrings(
        pageTitle: "螢幕控制",
        intro: "清潔螢幕，或暫時把畫面蓋住。",
        cleaningTitle: "清潔",
        cleaningCaption: "鎖定鍵盤，方便擦拭。",
        blackoutTitle: "暫時黑畫面",
        blackoutCaption: "蓋住每一塊螢幕，包括全螢幕 App。畫面上沒有字。點一塊蓋板只關掉那一塊。再觸發一次會把每塊螢幕重新蓋上，一塊螢幕只有一層。按鍵和移動滑鼠都不會關掉蓋板。",
        blackoutNow: "現在黑畫面",
        accessibilityCaption: "這個快捷鍵需要輔助使用。尚未允許時，按鍵不會把畫面蓋黑，上面的按鈕仍然可用。",
        dockTitle: "限制 Dock 彈出",
        dockHubDescription: "滑鼠停在螢幕邊緣時不讓 Dock 彈出來",
        dockToggle: "滑鼠停在螢幕邊緣時不彈出",
        dockOffCaption: "只在系統已開啟「自動隱藏和顯示 Dock」時生效。打開或關閉時，Dock 會重新啟動一次。打開之後，Dock 預覽和點按 Dock 圖像也不會被滑鼠叫出來。",
        dockNeedsAutohide: "請先在「系統設定 → 桌面與 Dock」打開「自動隱藏和顯示 Dock」。",
        dockActiveCaption: "正在限制。結束 MTM 後會恢復原來的等待時間；下次啟動若仍開著，會再限制。意外結束後，等待時間可能還是很長，再次打開 MTM 會依開關恢復或重新限制。",
        dockAutohidePaused: "系統目前沒有自動隱藏，Dock 會一直顯示。重新打開自動隱藏後，這裡的限制會再生效。",
        dockFailed: "沒能改好 Dock，開關已關閉。"
    )

    static let zhHK = ScreenControlStrings(
        pageTitle: "螢幕控制",
        intro: "清潔螢幕，或者暫時將畫面蓋住。",
        cleaningTitle: "清潔",
        cleaningCaption: "鎖住鍵盤，方便抹乾淨。",
        blackoutTitle: "暫時黑畫面",
        blackoutCaption: "蓋住每一塊螢幕，包括全螢幕 App。畫面上冇字。點一塊蓋板只關掉嗰一塊。再觸發一次會把每塊螢幕重新蓋上，一塊螢幕只有一層。按鍵同郁滑鼠都唔會關掉蓋板。",
        blackoutNow: "而家黑畫面",
        accessibilityCaption: "呢個快捷鍵需要輔助使用。未允許時，按鍵唔會將畫面蓋黑，上面嘅按鈕仍然用得。",
        dockTitle: "限制程式塢彈出",
        dockHubDescription: "滑鼠停喺螢幕邊緣時唔畀程式塢彈出嚟",
        dockToggle: "滑鼠停喺螢幕邊緣時唔彈出",
        dockOffCaption: "只係系統已經開咗「自動隱藏同顯示程式塢」先生效。打開或者關閉時，程式塢會重新啟動一次。打開之後，程式塢預覽同㩒程式塢圖示都唔會畀滑鼠叫出嚟。",
        dockNeedsAutohide: "請先喺「系統設定 → 桌面與程式塢」打開「自動隱藏同顯示程式塢」。",
        dockActiveCaption: "限制緊。結束 MTM 之後會恢復原本嘅等待時間；下次啟動如果仍然開住，會再限制。意外結束之後，等待時間可能仍然好長，再次打開 MTM 會跟開關恢復或者重新限制。",
        dockAutohidePaused: "系統而家冇自動隱藏，程式塢會一直顯示。重新打開自動隱藏之後，呢度嘅限制會再生效。",
        dockFailed: "改唔到程式塢，開關已經關閉。"
    )

    static let uk = ScreenControlStrings(
        pageTitle: "Керування екраном",
        intro: "Протріть екран або ненадовго закрийте зображення.",
        cleaningTitle: "Очищення",
        cleaningCaption: "Блокує клавіатуру, щоб її можна було протерти.",
        blackoutTitle: "Затемнення",
        blackoutCaption: "Закриває кожен екран, включно з повноекранними програмами. На зображенні немає тексту. Клік по одній завісі закриває лише її. Повторний запуск знову закриває кожен екран, одна завіса на екран. Клавіша або рух вказівника не закривають.",
        blackoutNow: "Затемнити зараз",
        accessibilityCaption: "Цьому ярлику потрібен Універсальний доступ. Поки його немає, клавіші не затемнюють екран. Кнопка вище й далі працює.",
        dockTitle: "Обмежити появу Dock",
        dockHubDescription: "Не дає Dock з’являтися, коли вказівник стоїть біля краю екрана",
        dockToggle: "Не з’являтися, коли вказівник стоїть біля краю",
        dockOffCaption: "Працює лише коли ввімкнено «Автоматично ховати й показувати Dock». Увімкнення й вимкнення один раз перезапускають Dock. Поки обмеження ввімкнене, попередній перегляд Dock і клік по іконці теж не викликаються вказівником.",
        dockNeedsAutohide: "Спершу ввімкніть «Автоматично ховати й показувати Dock» у Системних параметрах, розділ «Робочий стіл і Dock».",
        dockActiveCaption: "Обмеження діє. Після виходу з MTM повернеться попередня затримка. Наступного запуску обмеження ввімкнеться знову, якщо перемикач лишиться ввімкненим. Після неочікуваного виходу затримка може лишитися довгою, доки MTM не відкриється і не врахує перемикач.",
        dockAutohidePaused: "Автоприховування зараз вимкнене, тож Dock лишається на екрані. Обмеження знову запрацює, коли автоприховування ввімкнуть.",
        dockFailed: "Не вдалося змінити Dock. Перемикач вимкнено."
    )
}
