import Foundation

// Contrato: docs/api.md (branch claude/project-thread-0o3gld), API v1.

public enum Assignee: String, Codable, Sendable { case me, agent }
public enum TaskStatus: String, Codable, Sendable { case todo, done }
public enum Urgency: String, Codable, CaseIterable, Sendable { case now, today, week
    public var title: String { switch self { case .now: "Agora"; case .today: "Hoje"; case .week: "Semana" } }
}
public enum Weight: String, Codable, CaseIterable, Sendable { case high, medium, low
    public var title: String { switch self { case .high: "Alto"; case .medium: "Médio"; case .low: "Baixo" } }
}

public enum AgentStage: String, Codable, CaseIterable, Sendable, Identifiable {
    case toDelegate = "to_delegate", withAgent = "with_agent", verify, returned, ok
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .toDelegate: "Para delegar"
        case .withAgent: "Com o agente"
        case .verify: "Verificar"
        case .returned: "Devolvida"
        case .ok: "Ok"
        }
    }
}

public enum BlockKind: String, Codable, Sendable { case task, habit, verification, briefing, sleep, other }

public struct LifeArea: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var name: String
    public var slug: String
    public var color: String
    public var position: Int
    public var archived: Bool?

    public init(id: Int, name: String, slug: String, color: String, position: Int, archived: Bool? = false) {
        self.id = id; self.name = name; self.slug = slug; self.color = color; self.position = position; self.archived = archived
    }
}

public struct RoutimeTask: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var lifeAreaId: Int
    public var area: LifeArea?
    public var title: String
    public var notes: String?
    public var assignee: Assignee
    public var status: TaskStatus
    public var agentStage: AgentStage?
    public var urgency: Urgency?
    public var weight: Weight?
    public var fixed: Bool?
    public var estimateMinutes: Int?
    public var briefing: String?
    public var doneCriteria: String?
    public var briefingMinutes: Int?
    public var verifyMinutes: Int?
    public var scheduledFor: String?
    public var startsAt: String?
    public var completedBy: Assignee?
    public var returnedCount: Int?

    public init(id: Int, lifeAreaId: Int, area: LifeArea? = nil, title: String, assignee: Assignee = .me,
                status: TaskStatus = .todo, agentStage: AgentStage? = nil, urgency: Urgency? = .today,
                weight: Weight? = .medium, estimateMinutes: Int? = 30, scheduledFor: String? = nil) {
        self.id = id; self.lifeAreaId = lifeAreaId; self.area = area; self.title = title
        self.assignee = assignee; self.status = status; self.agentStage = agentStage
        self.urgency = urgency; self.weight = weight; self.estimateMinutes = estimateMinutes
        self.scheduledFor = scheduledFor
    }

    public var isDone: Bool { status == .done }
    public var minutes: Int { estimateMinutes ?? 30 }
}

public struct Block: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var date: String
    public var startTime: String?
    public var minutes: Int
    public var lifeAreaId: Int?
    public var kind: BlockKind
    public var title: String
    public var taskId: Int?
    public var habitId: Int?
    public var fixed: Bool?

    public init(id: Int, date: String, startTime: String?, minutes: Int, lifeAreaId: Int?, kind: BlockKind, title: String) {
        self.id = id; self.date = date; self.startTime = startTime; self.minutes = minutes
        self.lifeAreaId = lifeAreaId; self.kind = kind; self.title = title
    }
}

public struct AreaMinutes: Codable, Hashable, Sendable, Identifiable {
    public var lifeAreaId: Int?   // nulo = verificação
    public var name: String
    public var minutes: Int
    public var id: Int { lifeAreaId ?? -1 }
    public init(lifeAreaId: Int?, name: String, minutes: Int) { self.lifeAreaId = lifeAreaId; self.name = name; self.minutes = minutes }
}

public struct Balance: Codable, Sendable, Equatable {
    public var date: String?
    public var total: Int
    public var reserved: Int
    public var free: Int
    public var byArea: [AreaMinutes]
    public init(date: String? = nil, total: Int = 1440, reserved: Int, free: Int, byArea: [AreaMinutes]) {
        self.date = date; self.total = total; self.reserved = reserved; self.free = free; self.byArea = byArea
    }
}

public struct Verification: Codable, Sendable {
    public var nextBlock: Block?
    public var waiting: [RoutimeTask]
}

public struct DayAlert: Codable, Hashable, Sendable {
    public var type: String
    public var taskId: Int?
    public var message: String
}

public struct DayPayload: Codable, Sendable {
    public var date: String
    public var closed: Bool
    public var balance: Balance
    public var tasks: [RoutimeTask]
    public var blocks: [Block]
    public var verification: Verification?
    public var alerts: [DayAlert]?
    public var agentMinutes: Int?
    public var work: WorkLoad?
}

public struct WorkLoad: Codable, Sendable, Equatable {
    public var limitMinutes: Int
    public var plannedMinutes: Int
    public var overMinutes: Int
}

public struct DaySettings: Codable, Sendable, Equatable {
    public var sleepStart: String
    public var sleepMinutes: Int
    public var workLimitMinutes: Int
    public var verificationSlots: [String]
    public var verificationMinutes: Int
}

public struct HabitWeekDay: Codable, Hashable, Sendable {
    public var date: String
    public var scheduled: Bool
    public var status: String?
}
public struct HabitWeekRow: Codable, Identifiable, Hashable, Sendable {
    public var habitId: Int
    public var name: String
    public var days: [HabitWeekDay]
    public var id: Int { habitId }
}

public struct FruitItem: Codable, Hashable, Sendable {
    public var taskId: Int
    public var title: String
    public var completedBy: Assignee?
}
public struct FruitArea: Codable, Identifiable, Hashable, Sendable {
    public var lifeAreaId: Int
    public var name: String
    public var color: String
    public var delivered: Int
    public var items: [FruitItem]
    public var id: Int { lifeAreaId }
}
public struct FruitsWeek: Codable, Sendable {
    public var start: String
    public var end: String
    public var total: Int
    public var areas: [FruitArea]
}

public struct Habit: Codable, Identifiable, Hashable, Sendable {
    public init(id: Int, name: String, lifeAreaId: Int, minutes: Int, weekdays: [Int], startTime: String?, minimalTitle: String?, minimalMinutes: Int?, active: Bool?, streak: Int?) {
        self.id = id; self.name = name; self.lifeAreaId = lifeAreaId; self.minutes = minutes; self.weekdays = weekdays
        self.startTime = startTime; self.minimalTitle = minimalTitle; self.minimalMinutes = minimalMinutes; self.active = active; self.streak = streak
    }
    public var id: Int
    public var name: String
    public var lifeAreaId: Int
    public var minutes: Int
    public var weekdays: [Int]
    public var startTime: String?
    public var minimalTitle: String?
    public var minimalMinutes: Int?
    public var active: Bool?
    public var streak: Int?
}

public struct WeeklyMetric: Codable, Identifiable, Sendable {
    public var lifeAreaId: Int
    public var name: String
    public var doneByMe: Int
    public var doneByAgent: Int
    public var verifyMinutes: Int
    public var returned: Int
    public var id: Int { lifeAreaId }
    public init(lifeAreaId: Int, name: String, doneByMe: Int, doneByAgent: Int, verifyMinutes: Int, returned: Int) {
        self.lifeAreaId = lifeAreaId; self.name = name; self.doneByMe = doneByMe
        self.doneByAgent = doneByAgent; self.verifyMinutes = verifyMinutes; self.returned = returned
    }
}

public struct AgentBoard: Codable, Sendable {
    public var stages: [String: [RoutimeTask]]
    public var waitingForMe: Int?
    public func tasks(in stage: AgentStage) -> [RoutimeTask] { stages[stage.rawValue] ?? [] }
}

public enum DiaryBlockType: String, Codable, CaseIterable, Sendable { case text, heading, todo, quote, task }

public struct DiaryBlock: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var position: Int
    public var type: DiaryBlockType
    public var content: String?
    public var checked: Bool?
    public var taskId: Int?
    public init(id: Int, position: Int, type: DiaryBlockType = .text, content: String? = "", checked: Bool? = false, taskId: Int? = nil) {
        self.id = id; self.position = position; self.type = type; self.content = content; self.checked = checked; self.taskId = taskId
    }
}

public struct DiaryPage: Codable, Sendable {
    public var date: String
    public var closedAt: String?
    public var blocks: [DiaryBlock]
}

public struct QuickLink: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var title: String
    public var url: String
    public var group: String?
    public var position: Int?
    public init(id: Int, title: String, url: String, group: String? = nil, position: Int? = nil) {
        self.id = id; self.title = title; self.url = url; self.group = group; self.position = position
    }
}

public struct AgentInfo: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var name: String
}
public struct AgentCreated: Codable, Sendable {
    public var agent: AgentInfo
    public var token: String
}
public struct VaultItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var title: String
    public var username: String?
    public var url: String?
    public var notes: String?
}
public struct DiaryHit: Codable, Identifiable, Hashable, Sendable {
    public var date: String
    public var blockId: Int
    public var snippet: String
    public var id: Int { blockId }
}

public struct DayLoad: Identifiable, Hashable, Sendable {
    public var date: String
    public var planned: Int
    public var limit: Int
    public var id: String { date }
    public var over: Bool { planned > limit }
}

/// Nota resgatada de um dia parecido (GET /diary/{date}/similar; nulo quando não há).
public struct SimilarNote: Codable, Sendable {
    public var date: String
    public var reason: String?
    public var excerpt: String?
}

/// Linha enxuta de GET /closures?from&to.
public struct ClosureRow: Codable, Identifiable, Hashable, Sendable {
    public var date: String
    public var closedAt: String?
    public var firstWords: String?
    public var doneByMe: Int?
    public var doneByAgent: Int?
    public var tasksDone: [String]?
    public var id: String { date }
}
