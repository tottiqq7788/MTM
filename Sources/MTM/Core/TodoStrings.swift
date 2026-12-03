// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct TodoFeatureStrings {
    let pageTitle: String
    let hubDescription: String
    let panelCaption: String
    let openButton: String
    let rootName: String
    let placeholder: String
    let deleteItemTitle: String
    let deleteItemMessageFormat: String
    let deleteProjectTitle: String
    let deleteProjectMessageFormat: String
    let cancel: String
    let deleteAction: String
    let pinKeepOpen: String
    let pinCloseOnClickOutside: String
    let addChild: String
    let newProject: String
    let saveFailed: String
    let loadFailed: String
    let filterAll: String
    let filterOpen: String
    let filterDone: String
}

extension FeatureStrings {
    static func todos(_ language: AppLanguage) -> TodoFeatureStrings {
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

extension TodoFeatureStrings {
    static let enUS = TodoFeatureStrings(
        pageTitle: "To-Dos",
        hubDescription: "A project tree of things to do, kept on this Mac.",
        panelCaption: "Projects and the things in them",
        openButton: "Open To-Dos",
        rootName: "Inbox",
        placeholder: "To-do",
        deleteItemTitle: "Delete to-do?",
        deleteItemMessageFormat: "“%@” will be deleted.",
        deleteProjectTitle: "Delete project?",
        deleteProjectMessageFormat: "“%@” and everything inside it will be deleted.",
        cancel: "Cancel",
        deleteAction: "Delete",
        pinKeepOpen: "Keep open",
        pinCloseOnClickOutside: "Close when you click outside",
        addChild: "Add project",
        newProject: "New project",
        saveFailed: "Couldn’t save to-dos.",
        loadFailed: "Couldn’t read to-dos. The file was left as it is.",
        filterAll: "All",
        filterOpen: "Incomplete",
        filterDone: "Completed")
    static let ptBR = TodoFeatureStrings(
        pageTitle: "Tarefas",
        hubDescription: "Uma árvore de projetos com tarefas, só neste Mac.",
        panelCaption: "Projetos e as tarefas dentro deles",
        openButton: "Abrir tarefas",
        rootName: "Caixa de entrada",
        placeholder: "Tarefa",
        deleteItemTitle: "Apagar tarefa?",
        deleteItemMessageFormat: "“%@” será apagada.",
        deleteProjectTitle: "Apagar projeto?",
        deleteProjectMessageFormat: "“%@” e tudo dentro dele serão apagados.",
        cancel: "Cancelar",
        deleteAction: "Apagar",
        pinKeepOpen: "Manter aberto",
        pinCloseOnClickOutside: "Fechar ao clicar fora",
        addChild: "Adicionar projeto",
        newProject: "Novo projeto",
        saveFailed: "Não foi possível salvar as tarefas.",
        loadFailed: "Não foi possível ler as tarefas. O arquivo foi mantido.",
        filterAll: "Todas",
        filterOpen: "Pendentes",
        filterDone: "Concluídas")
    static let tr = TodoFeatureStrings(
        pageTitle: "Yapılacaklar",
        hubDescription: "Yalnızca bu Mac’te duran bir proje ağacı.",
        panelCaption: "Projeler ve içlerindeki işler",
        openButton: "Yapılacakları aç",
        rootName: "Gelen kutusu",
        placeholder: "Yapılacak",
        deleteItemTitle: "Yapılacak silinsin mi?",
        deleteItemMessageFormat: "“%@” silinecek.",
        deleteProjectTitle: "Proje silinsin mi?",
        deleteProjectMessageFormat: "“%@” ve içindeki her şey silinecek.",
        cancel: "Vazgeç",
        deleteAction: "Sil",
        pinKeepOpen: "Açık kalsın",
        pinCloseOnClickOutside: "Dışarı tıklayınca kapat",
        addChild: "Proje ekle",
        newProject: "Yeni proje",
        saveFailed: "Yapılacaklar kaydedilemedi.",
        loadFailed: "Yapılacaklar okunamadı. Dosyaya dokunulmadı.",
        filterAll: "Tümü",
        filterOpen: "Tamamlanmamış",
        filterDone: "Tamamlanan")
    static let ru = TodoFeatureStrings(
        pageTitle: "Дела",
        hubDescription: "Дерево проектов с делами, только на этом Mac.",
        panelCaption: "Проекты и дела в них",
        openButton: "Открыть дела",
        rootName: "Входящие",
        placeholder: "Дело",
        deleteItemTitle: "Удалить дело?",
        deleteItemMessageFormat: "«%@» будет удалено.",
        deleteProjectTitle: "Удалить проект?",
        deleteProjectMessageFormat: "«%@» и всё внутри будет удалено.",
        cancel: "Отмена",
        deleteAction: "Удалить",
        pinKeepOpen: "Не закрывать",
        pinCloseOnClickOutside: "Закрывать по щелчку снаружи",
        addChild: "Добавить проект",
        newProject: "Новый проект",
        saveFailed: "Не удалось сохранить дела.",
        loadFailed: "Не удалось прочитать дела. Файл не изменён.",
        filterAll: "Все",
        filterOpen: "Незавершённые",
        filterDone: "Завершённые")
    static let es = TodoFeatureStrings(
        pageTitle: "Tareas",
        hubDescription: "Un árbol de proyectos con tareas, solo en este Mac.",
        panelCaption: "Proyectos y sus tareas",
        openButton: "Abrir tareas",
        rootName: "Bandeja de entrada",
        placeholder: "Tarea",
        deleteItemTitle: "¿Eliminar tarea?",
        deleteItemMessageFormat: "Se eliminará “%@”.",
        deleteProjectTitle: "¿Eliminar proyecto?",
        deleteProjectMessageFormat: "Se eliminarán “%@” y todo lo que contiene.",
        cancel: "Cancelar",
        deleteAction: "Eliminar",
        pinKeepOpen: "Mantener abierto",
        pinCloseOnClickOutside: "Cerrar al hacer clic fuera",
        addChild: "Añadir proyecto",
        newProject: "Nuevo proyecto",
        saveFailed: "No se pudieron guardar las tareas.",
        loadFailed: "No se pudieron leer las tareas. El archivo no se tocó.",
        filterAll: "Todas",
        filterOpen: "Pendientes",
        filterDone: "Completadas")
    static let sk = TodoFeatureStrings(
        pageTitle: "Úlohy",
        hubDescription: "Strom projektov s úlohami, len na tomto Macu.",
        panelCaption: "Projekty a úlohy v nich",
        openButton: "Otvoriť úlohy",
        rootName: "Doručené",
        placeholder: "Úloha",
        deleteItemTitle: "Zmazať úlohu?",
        deleteItemMessageFormat: "„%@“ sa zmaže.",
        deleteProjectTitle: "Zmazať projekt?",
        deleteProjectMessageFormat: "Zmaže sa „%@“ aj všetko v ňom.",
        cancel: "Zrušiť",
        deleteAction: "Zmazať",
        pinKeepOpen: "Nechať otvorené",
        pinCloseOnClickOutside: "Zavrieť po kliknutí mimo",
        addChild: "Pridať projekt",
        newProject: "Nový projekt",
        saveFailed: "Úlohy sa nepodarilo uložiť.",
        loadFailed: "Úlohy sa nepodarilo prečítať. Súbor ostal nedotknutý.",
        filterAll: "Všetky",
        filterOpen: "Nedokončené",
        filterDone: "Dokončené")
    static let de = TodoFeatureStrings(
        pageTitle: "Aufgaben",
        hubDescription: "Ein Projektbaum mit Aufgaben, nur auf diesem Mac.",
        panelCaption: "Projekte und ihre Aufgaben",
        openButton: "Aufgaben öffnen",
        rootName: "Eingang",
        placeholder: "Aufgabe",
        deleteItemTitle: "Aufgabe löschen?",
        deleteItemMessageFormat: "„%@“ wird gelöscht.",
        deleteProjectTitle: "Projekt löschen?",
        deleteProjectMessageFormat: "„%@“ und alles darin werden gelöscht.",
        cancel: "Abbrechen",
        deleteAction: "Löschen",
        pinKeepOpen: "Offen lassen",
        pinCloseOnClickOutside: "Beim Klick daneben schließen",
        addChild: "Projekt hinzufügen",
        newProject: "Neues Projekt",
        saveFailed: "Aufgaben konnten nicht gesichert werden.",
        loadFailed: "Aufgaben konnten nicht gelesen werden. Die Datei blieb unverändert.",
        filterAll: "Alle",
        filterOpen: "Offen",
        filterDone: "Erledigt")
    static let fr = TodoFeatureStrings(
        pageTitle: "Tâches",
        hubDescription: "Un arbre de projets et de tâches, seulement sur ce Mac.",
        panelCaption: "Projets et tâches qu’ils contiennent",
        openButton: "Ouvrir les tâches",
        rootName: "Boîte de réception",
        placeholder: "Tâche",
        deleteItemTitle: "Supprimer la tâche\u{00A0}?",
        deleteItemMessageFormat: "«\u{00A0}%@\u{00A0}» sera supprimée.",
        deleteProjectTitle: "Supprimer le projet\u{00A0}?",
        deleteProjectMessageFormat: "«\u{00A0}%@\u{00A0}» et tout ce qu’il contient seront supprimés.",
        cancel: "Annuler",
        deleteAction: "Supprimer",
        pinKeepOpen: "Garder ouvert",
        pinCloseOnClickOutside: "Fermer en cliquant à l’extérieur",
        addChild: "Ajouter un projet",
        newProject: "Nouveau projet",
        saveFailed: "Impossible d’enregistrer les tâches.",
        loadFailed: "Impossible de lire les tâches. Le fichier n’a pas été modifié.",
        filterAll: "Toutes",
        filterOpen: "À faire",
        filterDone: "Terminées")
    static let it = TodoFeatureStrings(
        pageTitle: "Attività",
        hubDescription: "Un albero di progetti con attività, solo su questo Mac.",
        panelCaption: "Progetti e attività al loro interno",
        openButton: "Apri attività",
        rootName: "Posta in arrivo",
        placeholder: "Attività",
        deleteItemTitle: "Eliminare l’attività?",
        deleteItemMessageFormat: "“%@” verrà eliminata.",
        deleteProjectTitle: "Eliminare il progetto?",
        deleteProjectMessageFormat: "“%@” e tutto ciò che contiene verranno eliminati.",
        cancel: "Annulla",
        deleteAction: "Elimina",
        pinKeepOpen: "Tieni aperto",
        pinCloseOnClickOutside: "Chiudi quando fai clic fuori",
        addChild: "Aggiungi progetto",
        newProject: "Nuovo progetto",
        saveFailed: "Impossibile salvare le attività.",
        loadFailed: "Impossibile leggere le attività. Il file non è stato modificato.",
        filterAll: "Tutte",
        filterOpen: "Da fare",
        filterDone: "Completate")
    static let ja = TodoFeatureStrings(
        pageTitle: "やること",
        hubDescription: "この Mac だけに置く、プロジェクトのツリーです。",
        panelCaption: "プロジェクトと、その中の項目",
        openButton: "やることを開く",
        rootName: "受信トレイ",
        placeholder: "やること",
        deleteItemTitle: "この項目を削除しますか？",
        deleteItemMessageFormat: "「%@」を削除します。",
        deleteProjectTitle: "このプロジェクトを削除しますか？",
        deleteProjectMessageFormat: "「%@」と、その中身をすべて削除します。",
        cancel: "キャンセル",
        deleteAction: "削除",
        pinKeepOpen: "開いたままにする",
        pinCloseOnClickOutside: "外をクリックしたら閉じる",
        addChild: "プロジェクトを追加",
        newProject: "新しいプロジェクト",
        saveFailed: "やることを保存できませんでした。",
        loadFailed: "やることを読めませんでした。ファイルはそのままです。",
        filterAll: "すべて",
        filterOpen: "未完了",
        filterDone: "完了")
    static let ko = TodoFeatureStrings(
        pageTitle: "할 일",
        hubDescription: "이 Mac에만 두는 프로젝트 트리입니다.",
        panelCaption: "프로젝트와 그 안의 할 일",
        openButton: "할 일 열기",
        rootName: "받은 편지함",
        placeholder: "할 일",
        deleteItemTitle: "할 일을 삭제할까요?",
        deleteItemMessageFormat: "“%@”이(가) 삭제됩니다.",
        deleteProjectTitle: "프로젝트를 삭제할까요?",
        deleteProjectMessageFormat: "“%@”과(와) 그 안의 모든 항목이 삭제됩니다.",
        cancel: "취소",
        deleteAction: "삭제",
        pinKeepOpen: "열어 두기",
        pinCloseOnClickOutside: "바깥을 클릭하면 닫기",
        addChild: "프로젝트 추가",
        newProject: "새 프로젝트",
        saveFailed: "할 일을 저장하지 못했습니다.",
        loadFailed: "할 일을 읽지 못했습니다. 파일은 그대로 두었습니다.",
        filterAll: "전체",
        filterOpen: "미완료",
        filterDone: "완료")
    static let zhHans = TodoFeatureStrings(
        pageTitle: "待办",
        hubDescription: "只放在这台 Mac 上的项目树和待办。",
        panelCaption: "项目和其中的待办",
        openButton: "打开待办",
        rootName: "收件箱",
        placeholder: "待办",
        deleteItemTitle: "删除待办？",
        deleteItemMessageFormat: "「%@」会被删掉。",
        deleteProjectTitle: "删除项目？",
        deleteProjectMessageFormat: "「%@」和里面的内容会被删掉。",
        cancel: "取消",
        deleteAction: "删除",
        pinKeepOpen: "保持打开",
        pinCloseOnClickOutside: "点外面时收起",
        addChild: "添加子项目",
        newProject: "新项目",
        saveFailed: "待办没能保存。",
        loadFailed: "待办没能读出来，没有覆盖原来的文件。",
        filterAll: "全部",
        filterOpen: "未完成",
        filterDone: "已完成")
    static let zhTW = TodoFeatureStrings(
        pageTitle: "待辦",
        hubDescription: "只放在這台 Mac 上的專案樹和待辦。",
        panelCaption: "專案和其中的待辦",
        openButton: "打開待辦",
        rootName: "收件匣",
        placeholder: "待辦",
        deleteItemTitle: "刪除待辦？",
        deleteItemMessageFormat: "「%@」會被刪掉。",
        deleteProjectTitle: "刪除專案？",
        deleteProjectMessageFormat: "「%@」和裡面的內容會被刪掉。",
        cancel: "取消",
        deleteAction: "刪除",
        pinKeepOpen: "保持打開",
        pinCloseOnClickOutside: "點外面時收起",
        addChild: "加入子專案",
        newProject: "新專案",
        saveFailed: "待辦沒能儲存。",
        loadFailed: "待辦沒能讀出來，沒有覆蓋原來的檔案。",
        filterAll: "全部",
        filterOpen: "未完成",
        filterDone: "已完成")
    static let zhHK = TodoFeatureStrings(
        pageTitle: "待辦",
        hubDescription: "只放在這部 Mac 上的專案樹和待辦。",
        panelCaption: "專案和其中的待辦",
        openButton: "打開待辦",
        rootName: "收件箱",
        placeholder: "待辦",
        deleteItemTitle: "刪除待辦？",
        deleteItemMessageFormat: "「%@」會被刪掉。",
        deleteProjectTitle: "刪除專案？",
        deleteProjectMessageFormat: "「%@」和裡面的內容會被刪掉。",
        cancel: "取消",
        deleteAction: "刪除",
        pinKeepOpen: "保持打開",
        pinCloseOnClickOutside: "點外面時收起",
        addChild: "加入子專案",
        newProject: "新專案",
        saveFailed: "待辦沒能儲存。",
        loadFailed: "待辦沒能讀出來，沒有覆蓋原來的檔案。",
        filterAll: "全部",
        filterOpen: "未完成",
        filterDone: "已完成")
    static let uk = TodoFeatureStrings(
        pageTitle: "Справи",
        hubDescription: "Дерево проєктів зі справами, лише на цьому Mac.",
        panelCaption: "Проєкти і справи в них",
        openButton: "Відкрити справи",
        rootName: "Вхідні",
        placeholder: "Справа",
        deleteItemTitle: "Видалити справу?",
        deleteItemMessageFormat: "«%@» буде видалено.",
        deleteProjectTitle: "Видалити проєкт?",
        deleteProjectMessageFormat: "«%@» і все всередині буде видалено.",
        cancel: "Скасувати",
        deleteAction: "Видалити",
        pinKeepOpen: "Не закривати",
        pinCloseOnClickOutside: "Закривати клацанням ззовні",
        addChild: "Додати проєкт",
        newProject: "Новий проєкт",
        saveFailed: "Не вдалося зберегти справи.",
        loadFailed: "Не вдалося прочитати справи. Файл не змінено.",
        filterAll: "Усі",
        filterOpen: "Незавершені",
        filterDone: "Завершені")
}

struct TodoLoopStrings {
    var today: String
    var planner: String
    var schedule: String
    var projects: String
    var tags: String
    var tomorrow: String
    var remaining: String
    var worked: String
    var done: String
    var finish: String
    var add: String
    var focus: String
    var start: String
    var notes: String
    var project: String
    var priority: String
    var due: String
    var estimate: String
    var spent: String
    var subtasks: String
    var addSubtask: String
    var none: String
    var low: String
    var medium: String
    var high: String
    var overdue: String
    var planned: String
    var noTasks: String
    var allDone: String
    var placeholder: String
    var pause: String
    var resume: String
    var complete: String
    var skip: String
    var onBreak: String
    var summaryTitle: String
    var moveTomorrow: String
    var confirm: String
    var newTag: String
    var unscheduled: String
    var rename: String
    var addTask: String
    var noPlanned: String
    var addTime: String

    static func resolve(_ language: AppLanguage) -> TodoLoopStrings {
        switch language {
        case .zhHans: return .zhHans
        case .zhTW, .zhHK: return .zhHant
        default: return .en
        }
    }

    static let en = TodoLoopStrings(
        today: "Today", planner: "Planner", schedule: "Schedule", projects: "Projects", tags: "Tags",
        tomorrow: "Tomorrow", remaining: "Remaining", worked: "Worked today", done: "Done",
        finish: "Finish day", add: "Add", focus: "Focus", start: "Play", notes: "Notes",
        project: "Project", priority: "Priority", due: "Due", estimate: "Estimate", spent: "Spent",
        subtasks: "Subtasks", addSubtask: "Add subtask", none: "None", low: "Low", medium: "Medium",
        high: "High", overdue: "Overdue", planned: "Planned", noTasks: "Nothing here",
        allDone: "All done", placeholder: "Task", pause: "Pause", resume: "Resume", complete: "Done",
        skip: "Skip", onBreak: "Break", summaryTitle: "The day is done", moveTomorrow: "Move to tomorrow",
        confirm: "Confirm", newTag: "New tag", unscheduled: "Not scheduled", rename: "Rename",
        addTask: "Add task", noPlanned: "No tasks planned for today",
        addTime: "Add a time")

    static let zhHans = TodoLoopStrings(
        today: "今天", planner: "规划", schedule: "日程", projects: "项目", tags: "标签",
        tomorrow: "明天", remaining: "剩余", worked: "今天已工作", done: "已完成",
        finish: "结束今天", add: "添加", focus: "专注", start: "播放", notes: "备注",
        project: "项目", priority: "优先级", due: "到期", estimate: "预计", spent: "已用",
        subtasks: "子任务", addSubtask: "添加子任务", none: "无", low: "低", medium: "中",
        high: "高", overdue: "逾期", planned: "预计", noTasks: "这里还是空的",
        allDone: "都做完了", placeholder: "任务", pause: "暂停", resume: "继续", complete: "完成",
        skip: "跳过", onBreak: "休息", summaryTitle: "今天结束了", moveTomorrow: "移到明天",
        confirm: "确认", newTag: "新标签", unscheduled: "还没排时间", rename: "改名",
        addTask: "添加任务", noPlanned: "今天还没有计划的任务",
        addTime: "添加时间")

    static let zhHant = TodoLoopStrings(
        today: "今天", planner: "規劃", schedule: "日程", projects: "專案", tags: "標籤",
        tomorrow: "明天", remaining: "剩餘", worked: "今天已工作", done: "已完成",
        finish: "結束今天", add: "加入", focus: "專注", start: "播放", notes: "備註",
        project: "專案", priority: "優先級", due: "到期", estimate: "預計", spent: "已用",
        subtasks: "子任務", addSubtask: "加入子任務", none: "無", low: "低", medium: "中",
        high: "高", overdue: "逾期", planned: "預計", noTasks: "這裡還是空的",
        allDone: "都做完了", placeholder: "任務", pause: "暫停", resume: "繼續", complete: "完成",
        skip: "跳過", onBreak: "休息", summaryTitle: "今天結束了", moveTomorrow: "移到明天",
        confirm: "確認", newTag: "新標籤", unscheduled: "還沒排時間", rename: "改名",
        addTask: "加入任務", noPlanned: "今天還沒有計劃的任務",
        addTime: "加入時間")
}
