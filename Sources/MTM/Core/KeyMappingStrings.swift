// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct KeyMappingStrings {
    let pageTitle: String
    let caption: String
    let tottiHint: String
    let emptyList: String
    let addButton: String
    let activeNow: String
    let accessibilityCaption: String
    let tapStopped: String
    let newTitle: String
    let editTitle: String
    let nameLabel: String
    let namePlaceholder: String
    let sourceLabel: String
    let sourceEmpty: String
    let sourceCaption: String
    let targetLabel: String
    let targetEmpty: String
    let targetCaption: String
    let saveButton: String
    let deleteButton: String
    let duplicateName: String
    let duplicateSource: String
    let targetContainsTotti: String
    let identical: String
    let superKeyHint: String
    let searchArrow: String

    func message(_ failure: KeyMappingFailure) -> String {
        switch failure {
        case .emptyName, .missingSource, .missingTarget, .bareSpace: return sourceCaption
        case .duplicateName: return duplicateName
        case .duplicateSource: return duplicateSource
        case .targetContainsTotti: return targetContainsTotti
        case .identical: return identical
        }
    }
}

extension FeatureStrings {
    static func keyMapping(_ language: AppLanguage) -> KeyMappingStrings {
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

extension KeyMappingStrings {
    static let enUS = KeyMappingStrings(
        pageTitle: "Key mapping",
        caption: "Replace one key with another. The target stays down while the source is held, and comes up when it is released.",
        tottiHint: "A source that includes Totti needs Turn the space bar into the Totti key switched on under Super key.",
        emptyList: "No key mappings yet.",
        addButton: "Add mapping",
        activeNow: "Mapping now",
        accessibilityCaption: "Key mapping needs Accessibility. Until it is allowed, these keys stay as they are.",
        tapStopped: "Key mapping is not watching the keyboard. These keys stay as they are for now.",
        newTitle: "New mapping",
        editTitle: "Edit mapping",
        nameLabel: "Name",
        namePlaceholder: "For example: Left",
        sourceLabel: "Source key",
        sourceEmpty: "Click, then press the key to replace",
        sourceCaption: "The space bar, which still types a space when tapped, cannot be the source. Turn on the Totti key before recording a Totti combination.",
        targetLabel: "Target key",
        targetEmpty: "Click, then press the key to send",
        targetCaption: "It can be ←, →, A, or ⌘C. It cannot include the Totti key.",
        saveButton: "Save",
        deleteButton: "Delete",
        duplicateName: "That name is already used.",
        duplicateSource: "That key combination is already mapped.",
        targetContainsTotti: "The target cannot include the Totti key.",
        identical: "The source and the target are the same key.",
        superKeyHint: "Rules such as totti+J for the left arrow are in Key mapping.",
        searchArrow: "left arrow"
    )

    static let ptBR = KeyMappingStrings(
        pageTitle: "Mapeamento de teclas",
        caption: "Troca uma tecla por outra. O destino fica pressionado enquanto a origem estiver segurada e sobe quando ela é solta.",
        tottiHint: "Uma origem com Totti precisa de Usar a barra de espaço como tecla Totti ligado em Tecla super.",
        emptyList: "Ainda não há mapeamentos de teclas.",
        addButton: "Adicionar mapeamento",
        activeNow: "Mapeando agora",
        accessibilityCaption: "O mapeamento de teclas precisa de Acessibilidade. Até ser permitido, essas teclas continuam como estão.",
        tapStopped: "O mapeamento de teclas não está observando o teclado. Por enquanto, essas teclas continuam como estão.",
        newTitle: "Novo mapeamento",
        editTitle: "Editar mapeamento",
        nameLabel: "Nome",
        namePlaceholder: "Por exemplo: Esquerda",
        sourceLabel: "Tecla de origem",
        sourceEmpty: "Clique e pressione a tecla a substituir",
        sourceCaption: "A barra de espaço, que ainda digita um espaço no toque, não pode ser a origem. Ligue a tecla Totti antes de gravar uma combinação Totti.",
        targetLabel: "Tecla de destino",
        targetEmpty: "Clique e pressione a tecla a enviar",
        targetCaption: "Pode ser ←, →, A ou ⌘C. Não pode incluir a tecla Totti.",
        saveButton: "Salvar",
        deleteButton: "Excluir",
        duplicateName: "Esse nome já está em uso.",
        duplicateSource: "Essa combinação já está mapeada.",
        targetContainsTotti: "O destino não pode incluir a tecla Totti.",
        identical: "A origem e o destino são a mesma tecla.",
        superKeyHint: "Regras como totti+J para a seta esquerda ficam em Mapeamento de teclas.",
        searchArrow: "seta esquerda"
    )

    static let tr = KeyMappingStrings(
        pageTitle: "Tuş eşleme",
        caption: "Bir tuşu başka bir tuşla değiştirir. Kaynak basılıyken hedef basılı kalır, bırakılınca kalkar.",
        tottiHint: "Totti içeren bir kaynak için Süper tuş altında Boşluk çubuğunu Totti tuşu yap açık olmalıdır.",
        emptyList: "Henüz tuş eşlemesi yok.",
        addButton: "Eşleme ekle",
        activeNow: "Eşleniyor",
        accessibilityCaption: "Tuş eşleme Erişilebilirlik izni ister. İzin verilene kadar bu tuşlar olduğu gibi kalır.",
        tapStopped: "Tuş eşleme klavyeyi izlemiyor. Bu tuşlar şimdilik olduğu gibi kalır.",
        newTitle: "Yeni eşleme",
        editTitle: "Eşlemeyi düzenle",
        nameLabel: "Ad",
        namePlaceholder: "Örneğin: Sol",
        sourceLabel: "Kaynak tuş",
        sourceEmpty: "Tıklayın, sonra değiştirilecek tuşa basın",
        sourceCaption: "Dokununca hâlâ boşluk yazan boşluk çubuğu kaynak olamaz. Bir Totti bileşimi kaydetmeden önce Totti tuşunu açın.",
        targetLabel: "Hedef tuş",
        targetEmpty: "Tıklayın, sonra gönderilecek tuşa basın",
        targetCaption: "←, →, A veya ⌘C olabilir. Totti tuşunu içeremez.",
        saveButton: "Kaydet",
        deleteButton: "Sil",
        duplicateName: "Bu ad zaten kullanılıyor.",
        duplicateSource: "Bu tuş bileşimi zaten eşlendi.",
        targetContainsTotti: "Hedef Totti tuşunu içeremez.",
        identical: "Kaynak ve hedef aynı tuş.",
        superKeyHint: "Sol ok için totti+J gibi kurallar Tuş eşleme içindedir.",
        searchArrow: "sol ok"
    )

    static let ru = KeyMappingStrings(
        pageTitle: "Назначение клавиш",
        caption: "Заменяет одну клавишу другой. Цель остаётся нажатой, пока удерживается источник, и отпускается вместе с ним.",
        tottiHint: "Источник с Totti требует включённого Сделать пробел клавишей Totti в разделе Суперклавиша.",
        emptyList: "Назначений клавиш пока нет.",
        addButton: "Добавить назначение",
        activeNow: "Назначение работает",
        accessibilityCaption: "Назначению клавиш нужен Универсальный доступ. Пока его нет, эти клавиши остаются прежними.",
        tapStopped: "Назначение клавиш не следит за клавиатурой. Пока эти клавиши остаются прежними.",
        newTitle: "Новое назначение",
        editTitle: "Изменить назначение",
        nameLabel: "Название",
        namePlaceholder: "Например: Влево",
        sourceLabel: "Исходная клавиша",
        sourceEmpty: "Нажмите, затем клавишу, которую нужно заменить",
        sourceCaption: "Пробел, который по-прежнему вводит пробел, не может быть источником. Включите клавишу Totti, прежде чем записывать сочетание с Totti.",
        targetLabel: "Целевая клавиша",
        targetEmpty: "Нажмите, затем клавишу, которую нужно отправить",
        targetCaption: "Это может быть ←, →, A или ⌘C. Клавиша Totti недопустима.",
        saveButton: "Сохранить",
        deleteButton: "Удалить",
        duplicateName: "Такое название уже есть.",
        duplicateSource: "Это сочетание уже назначено.",
        targetContainsTotti: "Цель не может содержать клавишу Totti.",
        identical: "Источник и цель — одна и та же клавиша.",
        superKeyHint: "Правила вроде totti+J для стрелки влево находятся в Назначении клавиш.",
        searchArrow: "стрелка влево"
    )

    static let es = KeyMappingStrings(
        pageTitle: "Asignación de teclas",
        caption: "Sustituye una tecla por otra. El destino sigue pulsado mientras se mantiene el origen y se suelta al soltarlo.",
        tottiHint: "Un origen con Totti necesita Convertir la barra espaciadora en la tecla Totti activado en Tecla súper.",
        emptyList: "Todavía no hay asignaciones de teclas.",
        addButton: "Añadir asignación",
        activeNow: "Asignando ahora",
        accessibilityCaption: "La asignación de teclas necesita Accesibilidad. Hasta que se permita, estas teclas siguen igual.",
        tapStopped: "La asignación de teclas no está vigilando el teclado. Por ahora estas teclas siguen igual.",
        newTitle: "Nueva asignación",
        editTitle: "Editar asignación",
        nameLabel: "Nombre",
        namePlaceholder: "Por ejemplo: Izquierda",
        sourceLabel: "Tecla de origen",
        sourceEmpty: "Haz clic y pulsa la tecla que quieres sustituir",
        sourceCaption: "La barra espaciadora, que al tocarla sigue escribiendo un espacio, no puede ser el origen. Activa la tecla Totti antes de grabar una combinación Totti.",
        targetLabel: "Tecla de destino",
        targetEmpty: "Haz clic y pulsa la tecla que quieres enviar",
        targetCaption: "Puede ser ←, →, A o ⌘C. No puede incluir la tecla Totti.",
        saveButton: "Guardar",
        deleteButton: "Eliminar",
        duplicateName: "Ese nombre ya está en uso.",
        duplicateSource: "Esa combinación ya está asignada.",
        targetContainsTotti: "El destino no puede incluir la tecla Totti.",
        identical: "El origen y el destino son la misma tecla.",
        superKeyHint: "Las reglas como totti+J para la flecha izquierda están en Asignación de teclas.",
        searchArrow: "flecha izquierda"
    )

    static let sk = KeyMappingStrings(
        pageTitle: "Mapovanie klávesov",
        caption: "Nahradí jeden kláves iným. Cieľ zostane stlačený, kým držíte zdroj, a uvoľní sa spolu s ním.",
        tottiHint: "Zdroj s Totti vyžaduje zapnuté Použiť medzerník ako kláves Totti v časti Superkláves.",
        emptyList: "Zatiaľ nie sú žiadne mapovania klávesov.",
        addButton: "Pridať mapovanie",
        activeNow: "Mapovanie beží",
        accessibilityCaption: "Mapovanie klávesov potrebuje Zjednodušenie ovládania. Kým nie je povolené, tieto klávesy zostávajú pôvodné.",
        tapStopped: "Mapovanie klávesov nesleduje klávesnicu. Tieto klávesy zatiaľ zostávajú pôvodné.",
        newTitle: "Nové mapovanie",
        editTitle: "Upraviť mapovanie",
        nameLabel: "Názov",
        namePlaceholder: "Napríklad: Vľavo",
        sourceLabel: "Zdrojový kláves",
        sourceEmpty: "Kliknite a stlačte kláves, ktorý sa má nahradiť",
        sourceCaption: "Medzerník, ktorý pri ťuknutí stále píše medzeru, nemôže byť zdroj. Pred zaznamenaním kombinácie Totti zapnite kláves Totti.",
        targetLabel: "Cieľový kláves",
        targetEmpty: "Kliknite a stlačte kláves, ktorý sa má odoslať",
        targetCaption: "Môže to byť ←, →, A alebo ⌘C. Nemôže obsahovať kláves Totti.",
        saveButton: "Uložiť",
        deleteButton: "Odstrániť",
        duplicateName: "Tento názov sa už používa.",
        duplicateSource: "Táto kombinácia je už namapovaná.",
        targetContainsTotti: "Cieľ nemôže obsahovať kláves Totti.",
        identical: "Zdroj a cieľ sú ten istý kláves.",
        superKeyHint: "Pravidlá ako totti+J pre šípku vľavo sú v Mapovaní klávesov.",
        searchArrow: "šípka vľavo"
    )

    static let de = KeyMappingStrings(
        pageTitle: "Tastenbelegung",
        caption: "Ersetzt eine Taste durch eine andere. Das Ziel bleibt gedrückt, solange die Quelle gehalten wird, und kommt beim Loslassen wieder hoch.",
        tottiHint: "Eine Quelle mit Totti braucht Leertaste als Totti-Taste verwenden unter Supertaste.",
        emptyList: "Noch keine Tastenbelegungen.",
        addButton: "Belegung hinzufügen",
        activeNow: "Belegung aktiv",
        accessibilityCaption: "Die Tastenbelegung braucht Bedienungshilfen. Bis dahin bleiben diese Tasten unverändert.",
        tapStopped: "Die Tastenbelegung beobachtet die Tastatur nicht. Diese Tasten bleiben vorerst unverändert.",
        newTitle: "Neue Belegung",
        editTitle: "Belegung bearbeiten",
        nameLabel: "Name",
        namePlaceholder: "Zum Beispiel: Links",
        sourceLabel: "Quelltaste",
        sourceEmpty: "Klicken und dann die zu ersetzende Taste drücken",
        sourceCaption: "Die Leertaste, die beim Tippen weiterhin ein Leerzeichen schreibt, kann nicht die Quelle sein. Schalte die Totti-Taste ein, bevor du eine Totti-Kombination aufnimmst.",
        targetLabel: "Zieltaste",
        targetEmpty: "Klicken und dann die zu sendende Taste drücken",
        targetCaption: "Erlaubt sind ←, →, A oder ⌘C. Die Totti-Taste ist nicht erlaubt.",
        saveButton: "Sichern",
        deleteButton: "Löschen",
        duplicateName: "Dieser Name wird schon verwendet.",
        duplicateSource: "Diese Tastenkombination ist schon belegt.",
        targetContainsTotti: "Das Ziel darf die Totti-Taste nicht enthalten.",
        identical: "Quelle und Ziel sind dieselbe Taste.",
        superKeyHint: "Regeln wie totti+J für den Linkspfeil stehen in der Tastenbelegung.",
        searchArrow: "Linkspfeil"
    )

    static let fr = KeyMappingStrings(
        pageTitle: "Correspondance des touches",
        caption: "Remplace une touche par une autre. La touche cible reste enfoncée tant que la source l’est, puis se relève.",
        tottiHint: "Une source contenant Totti exige d’abord d’activer «\u{00A0}Faire de la barre d’espace la touche Totti\u{00A0}» dans Touche super.",
        emptyList: "Aucune correspondance pour le moment.",
        addButton: "Ajouter une correspondance",
        activeNow: "Correspondance active",
        accessibilityCaption: "La correspondance des touches a besoin de l’accessibilité. Tant qu’elle n’est pas autorisée, ces touches restent inchangées.",
        tapStopped: "La correspondance des touches n’écoute pas le clavier. Ces touches restent inchangées pour le moment.",
        newTitle: "Nouvelle correspondance",
        editTitle: "Modifier la correspondance",
        nameLabel: "Nom",
        namePlaceholder: "Par exemple\u{00A0}: Gauche",
        sourceLabel: "Touche source",
        sourceEmpty: "Cliquer, puis appuyer sur la touche à remplacer",
        sourceCaption: "La barre d’espace, qui saisit encore un espace, ne peut pas être la source. Activez la touche Totti avant d’enregistrer une combinaison Totti.",
        targetLabel: "Touche cible",
        targetEmpty: "Cliquer, puis appuyer sur la touche à envoyer",
        targetCaption: "Elle peut être ←, →, A ou ⌘C. Elle ne peut pas contenir la touche Totti.",
        saveButton: "Enregistrer",
        deleteButton: "Supprimer",
        duplicateName: "Ce nom est déjà utilisé.",
        duplicateSource: "Cette combinaison est déjà associée.",
        targetContainsTotti: "La cible ne peut pas contenir la touche Totti.",
        identical: "La source et la cible sont la même touche.",
        superKeyHint: "Les règles comme totti+J pour la flèche gauche sont dans Correspondance des touches.",
        searchArrow: "flèche gauche"
    )

    static let it = KeyMappingStrings(
        pageTitle: "Mappatura tasti",
        caption: "Sostituisce un tasto con un altro. La destinazione resta premuta finché tieni la sorgente e si alza quando la rilasci.",
        tottiHint: "Una sorgente con Totti richiede Trasforma la barra spaziatrice nel tasto Totti attivo in Tasto super.",
        emptyList: "Non ci sono ancora mappature dei tasti.",
        addButton: "Aggiungi mappatura",
        activeNow: "Mappatura attiva",
        accessibilityCaption: "La mappatura dei tasti richiede Accessibilità. Finché non è consentita, questi tasti restano come sono.",
        tapStopped: "La mappatura dei tasti non sta osservando la tastiera. Per ora questi tasti restano come sono.",
        newTitle: "Nuova mappatura",
        editTitle: "Modifica mappatura",
        nameLabel: "Nome",
        namePlaceholder: "Per esempio: Sinistra",
        sourceLabel: "Tasto sorgente",
        sourceEmpty: "Fai clic, poi premi il tasto da sostituire",
        sourceCaption: "La barra spaziatrice, che al tocco scrive ancora uno spazio, non può essere la sorgente. Attiva il tasto Totti prima di registrare una combinazione Totti.",
        targetLabel: "Tasto di destinazione",
        targetEmpty: "Fai clic, poi premi il tasto da inviare",
        targetCaption: "Può essere ←, →, A o ⌘C. Non può includere il tasto Totti.",
        saveButton: "Salva",
        deleteButton: "Elimina",
        duplicateName: "Questo nome è già in uso.",
        duplicateSource: "Questa combinazione è già mappata.",
        targetContainsTotti: "La destinazione non può includere il tasto Totti.",
        identical: "Sorgente e destinazione sono lo stesso tasto.",
        superKeyHint: "Le regole come totti+J per la freccia sinistra sono in Mappatura tasti.",
        searchArrow: "freccia sinistra"
    )

    static let ja = KeyMappingStrings(
        pageTitle: "キー割り当て",
        caption: "あるキーを別のキーに置き換えます。元のキーを押している間は置き換え先も押されたままになり、離すと上がります。",
        tottiHint: "Totti を含む元キーには、スーパーキーの「スペースバーを Totti キーにする」を先にオンにする必要があります。",
        emptyList: "キー割り当てはまだありません。",
        addButton: "割り当てを追加",
        activeNow: "割り当て中",
        accessibilityCaption: "キー割り当てにはアクセシビリティが必要です。許可されるまで、これらのキーはそのままです。",
        tapStopped: "キー割り当てはキーボードを監視していません。これらのキーは今のところそのままです。",
        newTitle: "新しい割り当て",
        editTitle: "割り当てを編集",
        nameLabel: "名前",
        namePlaceholder: "例：左",
        sourceLabel: "元のキー",
        sourceEmpty: "クリックして、置き換えるキーを押す",
        sourceCaption: "タップすると今もスペースを打つスペースバーは元のキーにできません。Totti の組み合わせを記録する前に Totti キーをオンにしてください。",
        targetLabel: "置き換え先",
        targetEmpty: "クリックして、送るキーを押す",
        targetCaption: "←、→、A、⌘C にできます。Totti キーは含められません。",
        saveButton: "保存",
        deleteButton: "削除",
        duplicateName: "その名前はすでに使われています。",
        duplicateSource: "そのキーの組み合わせはすでに割り当てられています。",
        targetContainsTotti: "置き換え先に Totti キーは含められません。",
        identical: "元のキーと置き換え先が同じです。",
        superKeyHint: "左矢印にする totti+J のような規則は「キー割り当て」にあります。",
        searchArrow: "左矢印"
    )

    static let ko = KeyMappingStrings(
        pageTitle: "키 매핑",
        caption: "한 키를 다른 키로 바꿉니다. 원본을 누르고 있는 동안 대상도 눌린 채로 있고, 놓으면 올라갑니다.",
        tottiHint: "Totti가 포함된 원본은 슈퍼 키에서 스페이스바를 Totti 키로 사용을 먼저 켜야 합니다.",
        emptyList: "아직 키 매핑이 없습니다.",
        addButton: "매핑 추가",
        activeNow: "매핑 중",
        accessibilityCaption: "키 매핑에는 손쉬운 사용 권한이 필요합니다. 허용되기 전에는 이 키들이 그대로입니다.",
        tapStopped: "키 매핑이 키보드를 보고 있지 않습니다. 이 키들은 당분간 그대로입니다.",
        newTitle: "새 매핑",
        editTitle: "매핑 편집",
        nameLabel: "이름",
        namePlaceholder: "예: 왼쪽",
        sourceLabel: "원본 키",
        sourceEmpty: "클릭한 다음 바꿀 키를 누르세요",
        sourceCaption: "짧게 누르면 여전히 공백을 입력하는 스페이스바는 원본이 될 수 없습니다. Totti 조합을 기록하기 전에 Totti 키를 켜세요.",
        targetLabel: "대상 키",
        targetEmpty: "클릭한 다음 보낼 키를 누르세요",
        targetCaption: "←, →, A 또는 ⌘C일 수 있습니다. Totti 키는 포함할 수 없습니다.",
        saveButton: "저장",
        deleteButton: "삭제",
        duplicateName: "그 이름은 이미 쓰이고 있습니다.",
        duplicateSource: "그 키 조합은 이미 매핑되어 있습니다.",
        targetContainsTotti: "대상에 Totti 키를 포함할 수 없습니다.",
        identical: "원본과 대상이 같은 키입니다.",
        superKeyHint: "왼쪽 화살표로 쓰는 totti+J 같은 규칙은 키 매핑에 있습니다.",
        searchArrow: "왼쪽 화살표"
    )

    static let zhHans = KeyMappingStrings(
        pageTitle: "按键映射",
        caption: "把一个按键换成另一个按键。按住期间目标键一直按着，松开才抬起。",
        tottiHint: "含 Totti 的源按键要先在「超级键」打开「把空格用作 Totti 键」。",
        emptyList: "还没有按键映射。",
        addButton: "新增映射",
        activeNow: "正在映射",
        accessibilityCaption: "按键映射需要辅助功能权限。未允许时，这些按键仍是原来的键。",
        tapStopped: "按键映射没有在监听。这些按键目前仍是原来的键。",
        newTitle: "新增映射",
        editTitle: "编辑映射",
        nameLabel: "名称",
        namePlaceholder: "例如：向左",
        sourceLabel: "源按键",
        sourceEmpty: "点击后按下要被换掉的键",
        sourceCaption: "点按仍是空格的那个键不能当源。Totti 组合要先打开 Totti 键。",
        targetLabel: "目标按键",
        targetEmpty: "点击后按下要发出去的键",
        targetCaption: "可以是 ←、→、A，也可以是 ⌘C。不能是 Totti 组合。",
        saveButton: "保存",
        deleteButton: "删除",
        duplicateName: "这个名称已经有了。",
        duplicateSource: "这个按键组合已经映射过了。",
        targetContainsTotti: "目标不能包含 Totti 键。",
        identical: "源按键和目标按键相同。",
        superKeyHint: "把 totti+J 换成左箭头这类规则，在「按键映射」。",
        searchArrow: "左箭头"
    )

    static let zhTW = KeyMappingStrings(
        pageTitle: "按鍵對應",
        caption: "把一個按鍵換成另一個按鍵。按住期間目標鍵會一直按著，鬆開才抬起。",
        tottiHint: "含 Totti 的來源按鍵要先在「超級鍵」打開「把空白鍵用作 Totti 鍵」。",
        emptyList: "還沒有按鍵對應。",
        addButton: "新增對應",
        activeNow: "正在對應",
        accessibilityCaption: "按鍵對應需要輔助使用權限。尚未允許時，這些按鍵仍是原來的鍵。",
        tapStopped: "按鍵對應沒有在監聽。這些按鍵目前仍是原來的鍵。",
        newTitle: "新增對應",
        editTitle: "編輯對應",
        nameLabel: "名稱",
        namePlaceholder: "例如：向左",
        sourceLabel: "來源按鍵",
        sourceEmpty: "點一下後按下要被換掉的鍵",
        sourceCaption: "點按仍是空白的那個鍵不能當來源。Totti 組合要先打開 Totti 鍵。",
        targetLabel: "目標按鍵",
        targetEmpty: "點一下後按下要送出的鍵",
        targetCaption: "可以是 ←、→、A，也可以是 ⌘C。不能是 Totti 組合。",
        saveButton: "儲存",
        deleteButton: "刪除",
        duplicateName: "這個名稱已經有了。",
        duplicateSource: "這個按鍵組合已經對應過了。",
        targetContainsTotti: "目標不能包含 Totti 鍵。",
        identical: "來源按鍵和目標按鍵相同。",
        superKeyHint: "把 totti+J 換成左箭頭這類規則，在「按鍵對應」。",
        searchArrow: "左箭頭"
    )

    static let zhHK = KeyMappingStrings(
        pageTitle: "按鍵映射",
        caption: "將一個按鍵換成另一個按鍵。按住期間目標鍵會一直按住，鬆開先至抬起。",
        tottiHint: "包含 Totti 嘅來源按鍵要先喺「超級鍵」打開「將空格用作 Totti 鍵」。",
        emptyList: "暫時未有按鍵映射。",
        addButton: "新增映射",
        activeNow: "映射緊",
        accessibilityCaption: "按鍵映射需要輔助使用權限。未允許時，呢啲按鍵仍然係原本嘅鍵。",
        tapStopped: "按鍵映射冇喺監聽。呢啲按鍵目前仍然係原本嘅鍵。",
        newTitle: "新增映射",
        editTitle: "編輯映射",
        nameLabel: "名稱",
        namePlaceholder: "例如：向左",
        sourceLabel: "來源按鍵",
        sourceEmpty: "㩒一下之後按要被換走嘅鍵",
        sourceCaption: "點按仍然係空格嗰個鍵唔可以做來源。Totti 組合要先打開 Totti 鍵。",
        targetLabel: "目標按鍵",
        targetEmpty: "㩒一下之後按要送出嘅鍵",
        targetCaption: "可以係 ←、→、A，亦可以係 ⌘C。唔可以係 Totti 組合。",
        saveButton: "儲存",
        deleteButton: "刪除",
        duplicateName: "呢個名稱已經有咗。",
        duplicateSource: "呢個按鍵組合已經映射過。",
        targetContainsTotti: "目標唔可以包含 Totti 鍵。",
        identical: "來源按鍵同目標按鍵相同。",
        superKeyHint: "將 totti+J 換成左箭嘴呢類規則，喺「按鍵映射」。",
        searchArrow: "左箭嘴"
    )

    static let uk = KeyMappingStrings(
        pageTitle: "Призначення клавіш",
        caption: "Замінює одну клавішу іншою. Ціль лишається натиснутою, поки утримується джерело, і відпускається разом із ним.",
        tottiHint: "Джерело з Totti потребує ввімкненого Зробити пробіл клавішею Totti в розділі Суперклавіша.",
        emptyList: "Призначень клавіш ще немає.",
        addButton: "Додати призначення",
        activeNow: "Призначення працює",
        accessibilityCaption: "Призначенню клавіш потрібен Універсальний доступ. Доки його немає, ці клавіші лишаються колишніми.",
        tapStopped: "Призначення клавіш не стежить за клавіатурою. Поки що ці клавіші лишаються колишніми.",
        newTitle: "Нове призначення",
        editTitle: "Змінити призначення",
        nameLabel: "Назва",
        namePlaceholder: "Наприклад: Ліворуч",
        sourceLabel: "Початкова клавіша",
        sourceEmpty: "Натисніть, потім клавішу, яку треба замінити",
        sourceCaption: "Пробіл, який і далі вводить пробіл, не може бути джерелом. Увімкніть клавішу Totti, перш ніж записувати поєднання з Totti.",
        targetLabel: "Цільова клавіша",
        targetEmpty: "Натисніть, потім клавішу, яку треба надіслати",
        targetCaption: "Це може бути ←, →, A або ⌘C. Клавіша Totti неприпустима.",
        saveButton: "Зберегти",
        deleteButton: "Видалити",
        duplicateName: "Така назва вже є.",
        duplicateSource: "Це поєднання вже призначено.",
        targetContainsTotti: "Ціль не може містити клавішу Totti.",
        identical: "Джерело і ціль — одна й та сама клавіша.",
        superKeyHint: "Правила на зразок totti+J для стрілки ліворуч є в Призначенні клавіш.",
        searchArrow: "стрілка ліворуч"
    )
}
