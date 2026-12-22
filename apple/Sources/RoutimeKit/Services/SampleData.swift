import Foundation

/// Dados de exemplo para o modo demonstração (sem servidor configurado).
public enum SampleData {
    public static let areas: [LifeArea] = [
        .init(id: 1, name: "Sono", slug: "sono", color: "#8E8E93", position: 0),
        .init(id: 2, name: "Eu", slug: "eu", color: "#30D158", position: 1),
        .init(id: 3, name: "Core", slug: "core", color: "#FF375F", position: 2),
        .init(id: 4, name: "Persona", slug: "persona", color: "#00C8D6", position: 3),
        .init(id: 5, name: "Casa", slug: "casa", color: "#FF9F0A", position: 4),
        .init(id: 6, name: "Igreja", slug: "igreja", color: "#5E5CE6", position: 5),
    ]

    static func area(_ id: Int) -> LifeArea { areas.first { $0.id == id }! }

    public static func tasks(date: String) -> [RoutimeTask] {
        func t(_ id: Int, _ a: Int, _ title: String, _ m: Int, _ w: Weight, agent: AgentStage? = nil) -> RoutimeTask {
            var x = RoutimeTask(id: id, lifeAreaId: a, area: area(a), title: title,
                                assignee: agent == nil ? .me : .agent, agentStage: agent,
                                weight: w, estimateMinutes: m, scheduledFor: date)
            x.verifyMinutes = 10; x.briefingMinutes = 5
            return x
        }
        return [
            t(1, 3, "Revisar PR do módulo de turmas", 45, .high),
            t(2, 4, "Responder urgência do cliente (WhatsApp)", 25, .high),
            t(3, 6, "Preparar a aula da EBD", 40, .medium),
            t(4, 5, "Mercado da semana", 50, .low),
            t(5, 3, "Implementar filtro de relatórios", 60, .medium, agent: .withAgent),
            t(6, 4, "Gerar testes da cobrança", 30, .medium, agent: .verify),
            t(7, 3, "Migrar tabela de matrículas", 40, .medium, agent: .toDelegate),
        ]
    }

    public static func blocks(date: String) -> [Block] {
        [
            .init(id: 1, date: date, startTime: "23:00", minutes: 480, lifeAreaId: 1, kind: .sleep, title: "Sono"),
            .init(id: 2, date: date, startTime: "06:00", minutes: 60, lifeAreaId: 2, kind: .habit, title: "Correr"),
            .init(id: 3, date: date, startTime: "09:00", minutes: 90, lifeAreaId: 3, kind: .task, title: "Revisar PR do módulo de turmas"),
            .init(id: 4, date: date, startTime: "11:00", minutes: 25, lifeAreaId: 4, kind: .task, title: "Responder urgência do cliente"),
            .init(id: 5, date: date, startTime: "16:00", minutes: 20, lifeAreaId: 3, kind: .verification, title: "Verificar entregas dos agentes"),
        ]
    }

    public static func balance(for blocks: [Block]) -> Balance {
        let reserved = min(1440, blocks.reduce(0) { $0 + $1.minutes })
        var byArea: [Int: Int] = [:]
        for b in blocks { byArea[b.lifeAreaId ?? -1, default: 0] += b.minutes }
        let rows = byArea.map { AreaMinutes(lifeAreaId: $0.key < 0 ? nil : $0.key, name: $0.key < 0 ? "Verificação" : area($0.key).name, minutes: $0.value) }
            .sorted { $0.id < $1.id }
        return Balance(reserved: reserved, free: 1440 - reserved, byArea: rows)
    }

    public static let metrics: [WeeklyMetric] = [
        .init(lifeAreaId: 3, name: "Core", doneByMe: 9, doneByAgent: 14, verifyMinutes: 130, returned: 3),
        .init(lifeAreaId: 4, name: "Persona", doneByMe: 6, doneByAgent: 8, verifyMinutes: 80, returned: 1),
        .init(lifeAreaId: 6, name: "Igreja", doneByMe: 3, doneByAgent: 0, verifyMinutes: 0, returned: 0),
        .init(lifeAreaId: 5, name: "Casa", doneByMe: 4, doneByAgent: 0, verifyMinutes: 0, returned: 0),
        .init(lifeAreaId: 2, name: "Eu", doneByMe: 7, doneByAgent: 0, verifyMinutes: 0, returned: 0),
    ]

    public static let links: [QuickLink] = [
        .init(id: 1, title: "GitHub", url: "https://github.com"),
        .init(id: 2, title: "Calendário", url: "https://calendar.google.com"),
        .init(id: 3, title: "Bíblia", url: "https://www.bibliaonline.com.br"),
    ]

    public static let diary: [DiaryBlock] = [
        .init(id: 1, position: 0, type: .heading, content: "O que importa hoje"),
        .init(id: 2, position: 1, type: .text, content: "Fechar o PR de turmas antes do almoço; urgência da Persona às 11h."),
        .init(id: 3, position: 2, type: .heading, content: "Diário"),
        .init(id: 4, position: 3, type: .todo, content: "Ligar para o tesoureiro da igreja", checked: false),
        .init(id: 5, position: 4, type: .heading, content: "Ideias soltas"),
        .init(id: 6, position: 5, type: .text, content: "Widget de saldo na tela de bloqueio."),
    ]
}

extension SampleData {
    public static let habitsWeek: [HabitWeekRow] = {
        let days = (21...27).map { "2026-12-\($0)" }
        func row(_ id: Int, _ name: String, _ sched: [Bool], _ st: [String?]) -> HabitWeekRow {
            .init(habitId: id, name: name, days: zip(days, zip(sched, st)).map { .init(date: $0, scheduled: $1.0, status: $1.1) })
        }
        return [
            row(1, "Correr", [true, true, false, true, false, true, false], ["done", "done", nil, "minimal", nil, nil, nil]),
            row(2, "Ler 20 min", [true, true, true, true, true, true, true], ["done", "skipped", "done", "done", nil, nil, nil]),
        ]
    }()
    public static let fruits = FruitsWeek(start: "2026-12-21", end: "2026-12-27", total: 3, areas: [
        .init(lifeAreaId: 3, name: "Core", color: "#FF375F", delivered: 2, items: [.init(taskId: 1, title: "Revisar PR de turmas", completedBy: .me), .init(taskId: 5, title: "Filtro de relatórios", completedBy: .agent)]),
        .init(lifeAreaId: 4, name: "Persona", color: "#00C8D6", delivered: 1, items: [.init(taskId: 2, title: "Urgência do cliente", completedBy: .me)]),
    ])
}

extension SampleData {
    public static let habits: [Habit] = [
        .init(id: 1, name: "Correr", lifeAreaId: 2, minutes: 60, weekdays: [1, 2, 3, 4, 5], startTime: "06:30", minimalTitle: "Caminhar 10 min", minimalMinutes: 10, active: true, streak: 6),
        .init(id: 2, name: "Leitura", lifeAreaId: 2, minutes: 30, weekdays: [0, 1, 2, 3, 4, 5, 6], startTime: nil, minimalTitle: "Ler 1 página", minimalMinutes: 5, active: true, streak: 12),
        .init(id: 3, name: "Preparar aula", lifeAreaId: 6, minutes: 40, weekdays: [3, 5], startTime: nil, minimalTitle: nil, minimalMinutes: nil, active: true, streak: 2),
    ]
}

extension SampleData {
    public static let closures: [ClosureRow] = {
        let t = Dates.string()
        return [
            .init(date: Dates.shift(t, days: -1), closedAt: nil, firstWords: "Revisão do módulo de turmas fechada; Persona estável", doneByMe: 5, doneByAgent: 3, tasksDone: []),
            .init(date: Dates.shift(t, days: -2), closedAt: nil, firstWords: "Dia de aula da EBD e mercado", doneByMe: 4, doneByAgent: 1, tasksDone: []),
            .init(date: Dates.shift(t, days: -7), closedAt: nil, firstWords: "Urgência da Persona pelo WhatsApp logo cedo", doneByMe: 6, doneByAgent: 2, tasksDone: []),
        ]
    }()
}
