// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct FinderActionsFeatureStrings {
    let pageTitle: String
    let hubTitle: String
    let settingsItemTitle: String
    let followTitle: String
    let followCaption: String
    let hubDescription: String
    let panelDescription: String
    let actionsNote: String
    let dismissTitle: String
    let dismissCaption: String
    let newFile: String
    let copyPath: String
    let jumpToClipboard: String
    let showDotFiles: String
    let hideDotFiles: String
    let pathsTitle: String
    let displayTitle: String
    let createInFolder: String
    let createBeside: String
    let multipleSelection: String
    let noLocation: String
    let nameLabel: String
    let cancel: String
    let create: String
    let nameConflict: String
    let invalidName: String
    let clipboardMissing: String
    let nothingSelected: String
    let actionFailed: String
    let defaultBaseName: String
}

extension FeatureStrings {
    static func finder(_ language: AppLanguage) -> FinderActionsFeatureStrings {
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
}

extension FinderActionsFeatureStrings {
    static let enUS = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Enhanced Finder",
        followTitle: "Follow Finder",
        followCaption: "When the menu bar panel opens while Finder is in front, it shows the Finder section. After you leave Finder, it uses the section you chose last.",
        hubDescription: "Create files, copy paths and jump to a clipboard path from the menu bar, and let ⌘Q close Finder windows.",
        panelDescription: "New files, paths and dot files in Finder.",
        actionsNote: "New files, copying a path, jumping to a clipboard path and showing or hiding dot files are in the menu bar’s Finder section.",
        dismissTitle: "⌘Q closes Finder windows and hides it",
        dismissCaption: "Only while Finder is in front. Finder does not quit.",
        newFile: "New file",
        copyPath: "Copy Path",
        jumpToClipboard: "Go to Clipboard Path",
        showDotFiles: "Show “.” Files",
        hideDotFiles: "Hide “.” Files",
        pathsTitle: "Paths",
        displayTitle: "Display",
        createInFolder: "Will create in: %@",
        createBeside: "Will create next to: %@",
        multipleSelection: "Select only one file or folder.",
        noLocation: "Open a Finder window first.",
        nameLabel: "Name",
        cancel: "Cancel",
        create: "Create",
        nameConflict: "A file with this name is already there. Choose another name.",
        invalidName: "Use a file name without slashes or colons.",
        clipboardMissing: "The clipboard is not a path that exists.",
        nothingSelected: "Select a file or folder in Finder first.",
        actionFailed: "That could not be finished.",
        defaultBaseName: "Untitled"
    )

    static let ptBR = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Finder avançado",
        followTitle: "Seguir o Finder",
        followCaption: "Quando o painel da barra de menus abre com o Finder à frente, mostra a seção Finder. Depois de sair do Finder, usa a seção escolhida por último.",
        hubDescription: "Crie arquivos, copie caminhos e vá ao caminho da área de transferência pela barra de menus, e deixe ⌘Q fechar as janelas do Finder.",
        panelDescription: "Novos arquivos, caminhos e arquivos “.” no Finder.",
        actionsNote: "Novos arquivos, copiar caminho, ir ao caminho da área de transferência e mostrar ou ocultar arquivos “.” ficam na seção Finder da barra de menus.",
        dismissTitle: "⌘Q fecha as janelas do Finder e o oculta",
        dismissCaption: "Só com o Finder à frente. O Finder não é encerrado.",
        newFile: "Novo arquivo",
        copyPath: "Copiar caminho",
        jumpToClipboard: "Ir ao caminho copiado",
        showDotFiles: "Mostrar arquivos “.”",
        hideDotFiles: "Ocultar arquivos “.”",
        pathsTitle: "Caminhos",
        displayTitle: "Exibição",
        createInFolder: "Será criado em: %@",
        createBeside: "Será criado ao lado de: %@",
        multipleSelection: "Selecione só um arquivo ou pasta.",
        noLocation: "Abra uma janela do Finder primeiro.",
        nameLabel: "Nome",
        cancel: "Cancelar",
        create: "Criar",
        nameConflict: "Já existe um arquivo com este nome. Escolha outro.",
        invalidName: "Use um nome sem barras ou dois-pontos.",
        clipboardMissing: "A área de transferência não tem um caminho que exista.",
        nothingSelected: "Selecione um arquivo ou pasta no Finder primeiro.",
        actionFailed: "Não foi possível concluir.",
        defaultBaseName: "Sem título"
    )

    static let tr = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Gelişmiş Finder",
        followTitle: "Finder’ı izle",
        followCaption: "Menü paneli Finder öndeyken açılırsa Finder bölümünü gösterir. Finder’dan çıkınca son seçtiğiniz bölümü kullanır.",
        hubDescription: "Menü çubuğundan dosya oluşturun, yol kopyalayın ve panodaki yola gidin; ⌘Q Finder pencerelerini kapatabilir.",
        panelDescription: "Finder’da yeni dosyalar, yollar ve “.” dosyaları.",
        actionsNote: "Yeni dosya, yol kopyalama, panodaki yola gitme ve “.” dosyalarını gösterme veya gizleme menü çubuğunun Finder bölümündedir.",
        dismissTitle: "⌘Q Finder pencerelerini kapatır ve gizler",
        dismissCaption: "Yalnızca Finder öndeyken. Finder kapanmaz.",
        newFile: "Yeni dosya",
        copyPath: "Yolu kopyala",
        jumpToClipboard: "Panodaki yola git",
        showDotFiles: "“.” dosyalarını göster",
        hideDotFiles: "“.” dosyalarını gizle",
        pathsTitle: "Yollar",
        displayTitle: "Görünüm",
        createInFolder: "Oluşturulacağı yer: %@",
        createBeside: "%@ yanına oluşturulacak",
        multipleSelection: "Yalnızca bir dosya veya klasör seçin.",
        noLocation: "Önce bir Finder penceresi açın.",
        nameLabel: "Ad",
        cancel: "Vazgeç",
        create: "Oluştur",
        nameConflict: "Bu ada sahip bir dosya zaten var. Başka bir ad seçin.",
        invalidName: "Eğik çizgi veya iki nokta üst üste içermeyen bir ad kullanın.",
        clipboardMissing: "Panoda var olan bir yol yok.",
        nothingSelected: "Önce Finder’da bir dosya veya klasör seçin.",
        actionFailed: "Bu tamamlanamadı.",
        defaultBaseName: "Adsız"
    )

    static let ru = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Расширенный Finder",
        followTitle: "Следовать за Finder",
        followCaption: "Если панель строки меню открывается, когда Finder на переднем плане, показывается раздел Finder. После ухода из Finder используется раздел, выбранный в прошлый раз.",
        hubDescription: "Создавайте файлы, копируйте пути и переходите к пути из буфера из строки меню, а ⌘Q может закрыть окна Finder.",
        panelDescription: "Новые файлы, пути и файлы «.» в Finder.",
        actionsNote: "Новые файлы, копирование пути, переход к пути из буфера и показ или скрытие файлов «.» находятся в разделе Finder строки меню.",
        dismissTitle: "⌘Q закрывает окна Finder и скрывает его",
        dismissCaption: "Только когда Finder на переднем плане. Finder не завершается.",
        newFile: "Новый файл",
        copyPath: "Копировать путь",
        jumpToClipboard: "Перейти к пути из буфера",
        showDotFiles: "Показать файлы «.»",
        hideDotFiles: "Скрыть файлы «.»",
        pathsTitle: "Пути",
        displayTitle: "Вид",
        createInFolder: "Будет создан в: %@",
        createBeside: "Будет создан рядом с: %@",
        multipleSelection: "Выберите только один файл или папку.",
        noLocation: "Сначала откройте окно Finder.",
        nameLabel: "Имя",
        cancel: "Отменить",
        create: "Создать",
        nameConflict: "Файл с таким именем уже есть. Выберите другое.",
        invalidName: "Имя не должно содержать косую черту или двоеточие.",
        clipboardMissing: "В буфере нет существующего пути.",
        nothingSelected: "Сначала выберите файл или папку в Finder.",
        actionFailed: "Не удалось завершить.",
        defaultBaseName: "Без имени"
    )

    static let es = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Finder mejorado",
        followTitle: "Seguir al Finder",
        followCaption: "Si el panel de la barra de menús se abre con el Finder delante, muestra la sección Finder. Al salir del Finder, usa la sección elegida la última vez.",
        hubDescription: "Crea archivos, copia rutas y ve a la ruta del portapapeles desde la barra de menús, y deja que ⌘Q cierre las ventanas del Finder.",
        panelDescription: "Archivos nuevos, rutas y archivos “.” en el Finder.",
        actionsNote: "Los archivos nuevos, copiar una ruta, ir a la ruta del portapapeles y mostrar u ocultar archivos “.” están en la sección Finder de la barra de menús.",
        dismissTitle: "⌘Q cierra las ventanas del Finder y lo oculta",
        dismissCaption: "Solo con el Finder delante. El Finder no se cierra.",
        newFile: "Nuevo archivo",
        copyPath: "Copiar ruta",
        jumpToClipboard: "Ir a la ruta copiada",
        showDotFiles: "Mostrar archivos “.”",
        hideDotFiles: "Ocultar archivos “.”",
        pathsTitle: "Rutas",
        displayTitle: "Visualización",
        createInFolder: "Se creará en: %@",
        createBeside: "Se creará junto a: %@",
        multipleSelection: "Selecciona solo un archivo o carpeta.",
        noLocation: "Abre primero una ventana del Finder.",
        nameLabel: "Nombre",
        cancel: "Cancelar",
        create: "Crear",
        nameConflict: "Ya hay un archivo con este nombre. Elige otro.",
        invalidName: "Usa un nombre sin barras ni dos puntos.",
        clipboardMissing: "El portapapeles no contiene una ruta que exista.",
        nothingSelected: "Selecciona primero un archivo o carpeta en el Finder.",
        actionFailed: "No se pudo completar.",
        defaultBaseName: "Sin título"
    )

    static let sk = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Rozšírený Finder",
        followTitle: "Sledovať Finder",
        followCaption: "Keď sa panel ponuky otvorí a Finder je v popredí, zobrazí časť Finder. Po odchode z Finderu sa použije naposledy zvolená časť.",
        hubDescription: "Z panela ponuky vytvárajte súbory, kopírujte cesty a prejdite na cestu zo schránky. ⌘Q môže zavrieť okná Finderu.",
        panelDescription: "Nové súbory, cesty a súbory „.“ vo Finderi.",
        actionsNote: "Nové súbory, kopírovanie cesty, prechod na cestu zo schránky a zobrazenie alebo skrytie súborov „.“ sú v časti Finder panela ponuky.",
        dismissTitle: "⌘Q zavrie okná Finderu a skryje ho",
        dismissCaption: "Len keď je Finder v popredí. Finder sa neukončí.",
        newFile: "Nový súbor",
        copyPath: "Kopírovať cestu",
        jumpToClipboard: "Prejsť na cestu zo schránky",
        showDotFiles: "Zobraziť súbory „.“",
        hideDotFiles: "Skryť súbory „.“",
        pathsTitle: "Cesty",
        displayTitle: "Zobrazenie",
        createInFolder: "Vytvorí sa v: %@",
        createBeside: "Vytvorí sa vedľa: %@",
        multipleSelection: "Vyberte len jeden súbor alebo priečinok.",
        noLocation: "Najprv otvorte okno Finderu.",
        nameLabel: "Názov",
        cancel: "Zrušiť",
        create: "Vytvoriť",
        nameConflict: "Súbor s týmto názvom už existuje. Zvoľte iný.",
        invalidName: "Použite názov bez lomítok a dvojbodiek.",
        clipboardMissing: "Schránka neobsahuje existujúcu cestu.",
        nothingSelected: "Najprv vo Finderi vyberte súbor alebo priečinok.",
        actionFailed: "Nepodarilo sa to dokončiť.",
        defaultBaseName: "Bez názvu"
    )

    static let de = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Erweiterter Finder",
        followTitle: "Finder folgen",
        followCaption: "Öffnet sich das Menüleistenfenster, während der Finder vorne ist, zeigt es den Finder-Bereich. Nach dem Verlassen des Finders gilt der zuletzt gewählte Bereich.",
        hubDescription: "Lege Dateien an, kopiere Pfade und springe aus der Menüleiste zu einem Pfad in der Zwischenablage. ⌘Q kann die Finder-Fenster schließen.",
        panelDescription: "Neue Dateien, Pfade und „.“-Dateien im Finder.",
        actionsNote: "Neue Dateien, Pfad kopieren, zum Pfad der Zwischenablage springen und „.“-Dateien ein- oder ausblenden liegen im Finder-Bereich der Menüleiste.",
        dismissTitle: "⌘Q schließt die Finder-Fenster und blendet ihn aus",
        dismissCaption: "Nur wenn der Finder vorne ist. Der Finder wird nicht beendet.",
        newFile: "Neue Datei",
        copyPath: "Pfad kopieren",
        jumpToClipboard: "Zum Pfad der Zwischenablage",
        showDotFiles: "„.“-Dateien einblenden",
        hideDotFiles: "„.“-Dateien ausblenden",
        pathsTitle: "Pfade",
        displayTitle: "Anzeige",
        createInFolder: "Wird erstellt in: %@",
        createBeside: "Wird erstellt neben: %@",
        multipleSelection: "Wähle nur eine Datei oder einen Ordner.",
        noLocation: "Öffne zuerst ein Finder-Fenster.",
        nameLabel: "Name",
        cancel: "Abbrechen",
        create: "Erstellen",
        nameConflict: "Eine Datei mit diesem Namen ist schon da. Wähle einen anderen.",
        invalidName: "Verwende einen Namen ohne Schrägstrich oder Doppelpunkt.",
        clipboardMissing: "Die Zwischenablage enthält keinen vorhandenen Pfad.",
        nothingSelected: "Wähle zuerst eine Datei oder einen Ordner im Finder.",
        actionFailed: "Das konnte nicht abgeschlossen werden.",
        defaultBaseName: "Unbenannt"
    )

    static let fr = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Finder amélioré",
        followTitle: "Suivre le Finder",
        followCaption: "Si le panneau de la barre des menus s’ouvre alors que le Finder est au premier plan, il affiche la section Finder. Quand le Finder n’est plus au premier plan, il reprend la section choisie la dernière fois.",
        hubDescription: "Créez des fichiers, copiez des chemins et ouvrez un chemin du presse-papiers depuis la barre des menus. ⌘Q peut fermer les fenêtres du Finder.",
        panelDescription: "Nouveaux fichiers, chemins et fichiers «.» dans le Finder.",
        actionsNote: "Les nouveaux fichiers, la copie de chemin, le saut vers le chemin du presse-papiers et l’affichage ou le masquage des fichiers «.» sont dans la section Finder de la barre des menus.",
        dismissTitle: "⌘Q ferme les fenêtres du Finder et le masque",
        dismissCaption: "Uniquement quand le Finder est au premier plan. Le Finder ne quitte pas.",
        newFile: "Nouveau fichier",
        copyPath: "Copier le chemin",
        jumpToClipboard: "Aller au chemin copié",
        showDotFiles: "Afficher les fichiers «.»",
        hideDotFiles: "Masquer les fichiers «.»",
        pathsTitle: "Chemins",
        displayTitle: "Affichage",
        createInFolder: "Sera créé dans: %@",
        createBeside: "Sera créé à côté de: %@",
        multipleSelection: "Sélectionnez un seul fichier ou dossier.",
        noLocation: "Ouvrez d’abord une fenêtre du Finder.",
        nameLabel: "Nom",
        cancel: "Annuler",
        create: "Créer",
        nameConflict: "Un fichier porte déjà ce nom. Choisissez-en un autre.",
        invalidName: "Utilisez un nom sans barre oblique ni deux-points.",
        clipboardMissing: "Le presse-papiers ne contient pas un chemin qui existe.",
        nothingSelected: "Sélectionnez d’abord un fichier ou un dossier dans le Finder.",
        actionFailed: "Impossible de terminer.",
        defaultBaseName: "Sans titre"
    )

    static let it = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Finder avanzato",
        followTitle: "Segui il Finder",
        followCaption: "Se il pannello della barra dei menu si apre mentre il Finder è in primo piano, mostra la sezione Finder. Dopo aver lasciato il Finder, usa la sezione scelta l’ultima volta.",
        hubDescription: "Crea file, copia percorsi e vai al percorso negli appunti dalla barra dei menu. ⌘Q può chiudere le finestre del Finder.",
        panelDescription: "Nuovi file, percorsi e file «.» nel Finder.",
        actionsNote: "Nuovi file, copia del percorso, salto al percorso negli appunti e mostrare o nascondere i file «.» sono nella sezione Finder della barra dei menu.",
        dismissTitle: "⌘Q chiude le finestre del Finder e lo nasconde",
        dismissCaption: "Solo quando il Finder è in primo piano. Il Finder non esce.",
        newFile: "Nuovo file",
        copyPath: "Copia percorso",
        jumpToClipboard: "Vai al percorso copiato",
        showDotFiles: "Mostra i file «.»",
        hideDotFiles: "Nascondi i file «.»",
        pathsTitle: "Percorsi",
        displayTitle: "Vista",
        createInFolder: "Verrà creato in: %@",
        createBeside: "Verrà creato accanto a: %@",
        multipleSelection: "Seleziona un solo file o una sola cartella.",
        noLocation: "Apri prima una finestra del Finder.",
        nameLabel: "Nome",
        cancel: "Annulla",
        create: "Crea",
        nameConflict: "Esiste già un file con questo nome. Scegline un altro.",
        invalidName: "Usa un nome senza barre o due punti.",
        clipboardMissing: "Gli appunti non contengono un percorso esistente.",
        nothingSelected: "Seleziona prima un file o una cartella nel Finder.",
        actionFailed: "Non è stato possibile completare.",
        defaultBaseName: "Senza titolo"
    )

    static let ja = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Finder 拡張",
        followTitle: "Finder に追従",
        followCaption: "メニューバーのパネルを開いたとき前面が Finder なら、「Finder」を表示します。Finder を離れたあとは、前回手動で選んだページに戻ります。",
        hubDescription: "メニューバーからファイルの作成、パスのコピー、クリップボードのパスへの移動ができます。⌘Q で Finder のウインドウを閉じられます。",
        panelDescription: "Finder での新規ファイル、パス、「.」ファイル。",
        actionsNote: "新規ファイル、パスのコピー、クリップボードのパスへの移動、「.」ファイルの表示と非表示はメニューバーの「Finder」にあります。",
        dismissTitle: "⌘Q で Finder のウインドウを閉じて隠す",
        dismissCaption: "Finder が前面にあるときだけです。Finder は終了しません。",
        newFile: "新規ファイル",
        copyPath: "パスをコピー",
        jumpToClipboard: "クリップボードのパスへ",
        showDotFiles: "「.」ファイルを表示",
        hideDotFiles: "「.」ファイルを非表示",
        pathsTitle: "パス",
        displayTitle: "表示",
        createInFolder: "作成先: %@",
        createBeside: "%@ の隣に作成",
        multipleSelection: "ファイルまたはフォルダを1つだけ選択してください。",
        noLocation: "先に Finder ウインドウを開いてください。",
        nameLabel: "名前",
        cancel: "キャンセル",
        create: "作成",
        nameConflict: "同じ名前のファイルが既にあります。別の名前にしてください。",
        invalidName: "スラッシュやコロンを含まない名前にしてください。",
        clipboardMissing: "クリップボードにあるのは存在するパスではありません。",
        nothingSelected: "先に Finder でファイルまたはフォルダを選択してください。",
        actionFailed: "完了できませんでした。",
        defaultBaseName: "名称未設定"
    )

    static let ko = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Finder 강화",
        followTitle: "Finder 따라가기",
        followCaption: "메뉴 막대 패널을 열 때 앞의 앱이 Finder이면 Finder 구역을 표시합니다. Finder를 떠나면 마지막으로 직접 고른 구역을 다시 씁니다.",
        hubDescription: "메뉴 막대에서 파일을 만들고, 경로를 복사하고, 클립보드 경로로 이동합니다. ⌘Q로 Finder 창을 닫을 수 있습니다.",
        panelDescription: "Finder의 새 파일, 경로, “.” 파일.",
        actionsNote: "새 파일, 경로 복사, 클립보드 경로로 이동, “.” 파일 표시/숨기기는 메뉴 막대의 Finder 구역에 있습니다.",
        dismissTitle: "⌘Q가 Finder 창을 닫고 숨김",
        dismissCaption: "Finder가 앞에 있을 때만 적용됩니다. Finder는 종료되지 않습니다.",
        newFile: "새 파일",
        copyPath: "경로 복사",
        jumpToClipboard: "클립보드 경로로 이동",
        showDotFiles: "“.” 파일 표시",
        hideDotFiles: "“.” 파일 숨기기",
        pathsTitle: "경로",
        displayTitle: "표시",
        createInFolder: "만들 위치: %@",
        createBeside: "%@ 옆에 만듦",
        multipleSelection: "파일이나 폴더를 하나만 선택하세요.",
        noLocation: "먼저 Finder 창을 여세요.",
        nameLabel: "이름",
        cancel: "취소",
        create: "만들기",
        nameConflict: "같은 이름의 파일이 이미 있습니다. 다른 이름을 고르세요.",
        invalidName: "슬래시나 콜론이 없는 이름을 사용하세요.",
        clipboardMissing: "클립보드에 있는 것은 존재하는 경로가 아닙니다.",
        nothingSelected: "먼저 Finder에서 파일이나 폴더를 선택하세요.",
        actionFailed: "끝내지 못했습니다.",
        defaultBaseName: "무제"
    )

    static let zhHans = FinderActionsFeatureStrings(
        pageTitle: "访达",
        hubTitle: "访达",
        settingsItemTitle: "访达增强",
        followTitle: "访达跟随",
        followCaption: "打开面板时若前台是访达，则显示访达分页；离开后仍用上次手动选择的分页。",
        hubDescription: "在菜单栏里新建文件、复制路径、跳转到剪贴板路径，并可让 ⌘Q 关闭访达窗口。",
        panelDescription: "在访达里新建文件、复制路径，以及显示或隐藏「.」文件。",
        actionsNote: "新建、复制路径、跳转到剪贴板路径、显示或隐藏「.」文件，都在菜单栏面板的「访达」里。",
        dismissTitle: "⌘Q 关闭访达窗口并隐藏",
        dismissCaption: "只在访达位于前台时生效。访达不会退出。",
        newFile: "新建",
        copyPath: "复制路径",
        jumpToClipboard: "跳转到剪贴板路径",
        showDotFiles: "显示「.」文件",
        hideDotFiles: "隐藏「.」文件",
        pathsTitle: "路径",
        displayTitle: "显示",
        createInFolder: "将创建在：%@",
        createBeside: "将创建在：%@ 旁边",
        multipleSelection: "请只选中一个文件或文件夹。",
        noLocation: "先在访达里打开一个文件夹。",
        nameLabel: "名称",
        cancel: "取消",
        create: "创建",
        nameConflict: "这个位置已经有同名文件。请换一个名称。",
        invalidName: "名称不能包含斜线或冒号。",
        clipboardMissing: "剪贴板里不是一个存在的路径。",
        nothingSelected: "请先在访达中选中文件或文件夹。",
        actionFailed: "没能完成。",
        defaultBaseName: "未命名"
    )

    static let zhTW = FinderActionsFeatureStrings(
        pageTitle: "訪達",
        hubTitle: "訪達",
        settingsItemTitle: "訪達增強",
        followTitle: "訪達跟隨",
        followCaption: "打開面板時若前景是訪達，則顯示訪達分頁；離開後仍用上次手動選擇的分頁。",
        hubDescription: "在選單列裡新增檔案、複製路徑、跳到剪貼簿路徑，並可讓 ⌘Q 關閉訪達視窗。",
        panelDescription: "在訪達裡新增檔案、複製路徑，以及顯示或隱藏「.」檔案。",
        actionsNote: "新增、複製路徑、跳到剪貼簿路徑、顯示或隱藏「.」檔案，都在選單列面板的「訪達」裡。",
        dismissTitle: "⌘Q 關閉訪達視窗並隱藏",
        dismissCaption: "只在訪達位於前景時生效。訪達不會結束。",
        newFile: "新增",
        copyPath: "複製路徑",
        jumpToClipboard: "跳到剪貼簿路徑",
        showDotFiles: "顯示「.」檔案",
        hideDotFiles: "隱藏「.」檔案",
        pathsTitle: "路徑",
        displayTitle: "顯示",
        createInFolder: "將建立在：%@",
        createBeside: "將建立在：%@ 旁邊",
        multipleSelection: "請只選取一個檔案或檔案夾。",
        noLocation: "先在訪達裡打開一個檔案夾。",
        nameLabel: "名稱",
        cancel: "取消",
        create: "建立",
        nameConflict: "這個位置已經有同名檔案。請換一個名稱。",
        invalidName: "名稱不能包含斜線或冒號。",
        clipboardMissing: "剪貼簿裡不是一個存在的路徑。",
        nothingSelected: "請先在訪達中選取檔案或檔案夾。",
        actionFailed: "沒能完成。",
        defaultBaseName: "未命名"
    )

    static let zhHK = FinderActionsFeatureStrings(
        pageTitle: "訪達",
        hubTitle: "訪達",
        settingsItemTitle: "訪達增強",
        followTitle: "訪達跟隨",
        followCaption: "打開面板時若前景是訪達，則顯示訪達分頁；離開後仍用上次手動選擇的分頁。",
        hubDescription: "在選單列裡新增檔案、複製路徑、跳到剪貼簿路徑，並可讓 ⌘Q 關閉訪達視窗。",
        panelDescription: "在訪達裡新增檔案、複製路徑，以及顯示或隱藏「.」檔案。",
        actionsNote: "新增、複製路徑、跳到剪貼簿路徑、顯示或隱藏「.」檔案，都在選單列面板的「訪達」裡。",
        dismissTitle: "⌘Q 關閉訪達視窗並隱藏",
        dismissCaption: "只在訪達位於前景時生效。訪達不會結束。",
        newFile: "新增",
        copyPath: "複製路徑",
        jumpToClipboard: "跳到剪貼簿路徑",
        showDotFiles: "顯示「.」檔案",
        hideDotFiles: "隱藏「.」檔案",
        pathsTitle: "路徑",
        displayTitle: "顯示",
        createInFolder: "將建立在：%@",
        createBeside: "將建立在：%@ 旁邊",
        multipleSelection: "請只選取一個檔案或資料夾。",
        noLocation: "先在訪達裡打開一個資料夾。",
        nameLabel: "名稱",
        cancel: "取消",
        create: "建立",
        nameConflict: "這個位置已經有同名檔案。請換一個名稱。",
        invalidName: "名稱不能包含斜線或冒號。",
        clipboardMissing: "剪貼簿裡不是一個存在的路徑。",
        nothingSelected: "請先在訪達中選取檔案或資料夾。",
        actionFailed: "沒能完成。",
        defaultBaseName: "未命名"
    )

    static let uk = FinderActionsFeatureStrings(
        pageTitle: "Finder",
        hubTitle: "Finder",
        settingsItemTitle: "Розширений Finder",
        followTitle: "Стежити за Finder",
        followCaption: "Якщо панель меню відкривається, коли Finder на передньому плані, показується розділ Finder. Після виходу з Finder використовується розділ, вибраний минулого разу.",
        hubDescription: "Створюйте файли, копіюйте шляхи й переходьте до шляху з буфера з панелі меню. ⌘Q може закрити вікна Finder.",
        panelDescription: "Нові файли, шляхи й файли «.» у Finder.",
        actionsNote: "Нові файли, копіювання шляху, перехід до шляху з буфера й показ або приховування файлів «.» є в розділі Finder панелі меню.",
        dismissTitle: "⌘Q закриває вікна Finder і ховає його",
        dismissCaption: "Лише коли Finder на передньому плані. Finder не завершується.",
        newFile: "Новий файл",
        copyPath: "Копіювати шлях",
        jumpToClipboard: "Перейти до шляху з буфера",
        showDotFiles: "Показати файли «.»",
        hideDotFiles: "Сховати файли «.»",
        pathsTitle: "Шляхи",
        displayTitle: "Показ",
        createInFolder: "Буде створено в: %@",
        createBeside: "Буде створено поруч із: %@",
        multipleSelection: "Виберіть лише один файл або теку.",
        noLocation: "Спершу відкрийте вікно Finder.",
        nameLabel: "Назва",
        cancel: "Скасувати",
        create: "Створити",
        nameConflict: "Файл із такою назвою вже є. Виберіть іншу.",
        invalidName: "Назва не може містити скісну риску або двокрапку.",
        clipboardMissing: "У буфері немає наявного шляху.",
        nothingSelected: "Спершу виберіть файл або теку у Finder.",
        actionFailed: "Не вдалося завершити.",
        defaultBaseName: "Без назви"
    )
}
