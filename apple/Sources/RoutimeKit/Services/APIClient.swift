import Foundation

public struct APIConfig: Sendable, Equatable {
    public var baseURL: URL
    public var token: String
    public init(baseURL: URL, token: String) { self.baseURL = baseURL; self.token = token }
}

public enum APIError: Error, LocalizedError {
    case http(Int, String)
    public var errorDescription: String? {
        switch self { case let .http(code, msg): "Servidor respondeu \(code): \(msg)" }
    }
}

struct Empty: Decodable {}

/// Cliente da API Laravel v1 (`/api/...`, Bearer token Sanctum). Contrato em docs/api.md do servidor.
public struct APIClient: Sendable {
    public var config: APIConfig
    public var session: URLSession

    public init(config: APIConfig, session: URLSession = .shared) { self.config = config; self.session = session }

    static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }

    static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }

    func request(_ method: String, _ path: String, query: [URLQueryItem] = [], body: (any Encodable)? = nil) async throws -> Data {
        var comps = URLComponents(url: config.baseURL.appendingPathComponent("api/" + path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { comps.queryItems = query }
        var req = URLRequest(url: comps.url!)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try Self.encoder().encode(AnyEncodable(body))
        }
        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw APIError.http(http.statusCode, String(decoding: data, as: UTF8.self))
        }
        return data
    }

    func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        try Self.decoder().decode(T.self, from: try await request("GET", path, query: query))
    }

    func send<T: Decodable>(_ method: String, _ path: String, body: (any Encodable)? = nil) async throws -> T {
        var data = try await request(method, path, body: body)
        if data.isEmpty { data = Data("{}".utf8) }
        return try Self.decoder().decode(T.self, from: data)
    }

    // MARK: Auth

    public static func login(baseURL: URL, email: String, password: String, device: String) async throws -> String {
        struct Body: Encodable { var email: String; var password: String; var deviceName: String }
        struct Resp: Decodable { var token: String }
        let c = APIClient(config: .init(baseURL: baseURL, token: ""))
        let r: Resp = try await c.send("POST", "auth/token", body: Body(email: email, password: password, deviceName: device))
        return r.token
    }

    // MARK: Leitura

    public func areas() async throws -> [LifeArea] { try await get("life-areas") }
    public func day(_ date: String? = nil) async throws -> DayPayload { try await get("day" + (date.map { "/\($0)" } ?? "")) }
    public func habits() async throws -> [Habit] { try await get("habits") }
    public func board() async throws -> AgentBoard { try await get("agents/board") }
    public func weeklyMetrics(start: String? = nil) async throws -> [WeeklyMetric] {
        try await get("metrics/weekly", query: start.map { [URLQueryItem(name: "start", value: $0)] } ?? [])
    }
    public func links() async throws -> [QuickLink] { try await get("links") }
    public func inbox() async throws -> [RoutimeTask] { try await get("tasks", query: [URLQueryItem(name: "inbox", value: "1")]) }

    // MARK: Tarefas

    public struct NewTask: Encodable {
        public var lifeAreaId: Int; public var title: String; public var urgency: Urgency
        public var weight: Weight; public var estimateMinutes: Int; public var scheduledFor: String?
        public init(lifeAreaId: Int, title: String, urgency: Urgency, weight: Weight, estimateMinutes: Int, scheduledFor: String?) {
            self.lifeAreaId = lifeAreaId; self.title = title; self.urgency = urgency
            self.weight = weight; self.estimateMinutes = estimateMinutes; self.scheduledFor = scheduledFor
        }
    }
    public func createTask(_ t: NewTask) async throws -> RoutimeTask { try await send("POST", "tasks", body: t) }
    public func complete(_ id: Int) async throws -> RoutimeTask { try await send("POST", "tasks/\(id)/complete") }
    public func reopen(_ id: Int) async throws -> RoutimeTask { try await send("POST", "tasks/\(id)/reopen") }
    public func delegate(_ id: Int, briefing: String, doneCriteria: String? = nil) async throws -> RoutimeTask {
        struct B: Encodable { var briefing: String; var doneCriteria: String? }
        return try await send("POST", "tasks/\(id)/delegate", body: B(briefing: briefing, doneCriteria: doneCriteria))
    }
    public func takeBack(_ id: Int) async throws -> RoutimeTask { try await send("POST", "tasks/\(id)/take-back") }
    public func approve(_ id: Int) async throws -> RoutimeTask { try await send("POST", "tasks/\(id)/approve") }
    public func giveBack(_ id: Int, reason: String) async throws -> RoutimeTask {
        try await send("POST", "tasks/\(id)/return", body: ["reason": reason])
    }

    // MARK: Hábitos e dia

    public func logHabit(_ id: Int, date: String, status: String) async throws {
        struct B: Encodable { var date: String; var status: String }
        let _: Empty = try await send("POST", "habits/\(id)/log", body: B(date: date, status: status))
    }
    public func closeDay(_ date: String, leftovers: [(taskId: Int, action: String)]) async throws {
        struct L: Encodable { var taskId: Int; var action: String }
        struct B: Encodable { var leftovers: [L] }
        let _: Empty = try await send("POST", "day/\(date)/close", body: B(leftovers: leftovers.map { L(taskId: $0.taskId, action: $0.action) }))
    }

    // MARK: Agentes, links, cofre, busca no diário, hábitos

    public func agents() async throws -> [AgentInfo] { try await get("agents") }
    public func createAgent(name: String) async throws -> AgentCreated { try await send("POST", "agents", body: ["name": name]) }
    public func revokeAgent(_ id: Int) async throws { let _: Empty = try await send("DELETE", "agents/\(id)") }

    public func addLink(title: String, url: String) async throws -> QuickLink {
        try await send("POST", "links", body: ["title": title, "url": url])
    }
    public func deleteLink(_ id: Int) async throws { let _: Empty = try await send("DELETE", "links/\(id)") }

    public func vault() async throws -> [VaultItem] { try await get("vault") }
    public func reveal(_ id: Int) async throws -> String {
        struct R: Decodable { var secret: String }
        let r: R = try await send("POST", "vault/\(id)/reveal")
        return r.secret
    }

    public func similarNote(_ date: String) async throws -> SimilarNote? {
        let data = try await request("GET", "diary/\(date)/similar")
        if data.isEmpty || String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) == "null" { return nil }
        return try? Self.decoder().decode(SimilarNote.self, from: data)
    }
    public func closures(from: String, to: String) async throws -> [ClosureRow] {
        try await get("closures", query: [URLQueryItem(name: "from", value: from), URLQueryItem(name: "to", value: to)])
    }
    public func moveTask(_ id: Int, to date: String) async throws {
        struct B: Encodable { var scheduledFor: String }
        let _: Empty = try await send("PATCH", "tasks/\(id)", body: B(scheduledFor: date))
    }
    public func tasks(on date: String) async throws -> [RoutimeTask] { try await get("tasks", query: [URLQueryItem(name: "date", value: date)]) }

    public func searchDiary(_ q: String) async throws -> [DiaryHit] { try await get("diary/search", query: [URLQueryItem(name: "q", value: q)]) }

    public struct NewHabit: Encodable {
        public var name: String; public var minutes: Int; public var weekdays: [Int]
        public var lifeAreaId: Int; public var minimalTitle: String?; public var minimalMinutes: Int?
        public init(name: String, minutes: Int, weekdays: [Int], lifeAreaId: Int, minimalTitle: String? = nil, minimalMinutes: Int? = nil) {
            self.name = name; self.minutes = minutes; self.weekdays = weekdays; self.lifeAreaId = lifeAreaId
            self.minimalTitle = minimalTitle; self.minimalMinutes = minimalMinutes
        }
    }
    public func createHabit(_ h: NewHabit) async throws -> Habit { try await send("POST", "habits", body: h) }

    // MARK: Semana e configurações

    public func habitsWeek(start: String? = nil) async throws -> [HabitWeekRow] {
        try await get("habits/week", query: start.map { [URLQueryItem(name: "start", value: $0)] } ?? [])
    }
    public func fruitsWeek(start: String? = nil) async throws -> FruitsWeek {
        try await get("fruits/week", query: start.map { [URLQueryItem(name: "start", value: $0)] } ?? [])
    }
    public func daySettings() async throws -> DaySettings { try await get("settings/day") }
    public func saveDaySettings(_ s: DaySettings) async throws -> DaySettings { try await send("PUT", "settings/day", body: s) }

    // MARK: Papéis

    public func createArea(name: String, color: String) async throws -> LifeArea {
        try await send("POST", "life-areas", body: ["name": name, "color": color])
    }
    public func renameArea(_ id: Int, name: String) async throws -> LifeArea {
        try await send("PATCH", "life-areas/\(id)", body: ["name": name])
    }
    public func archiveArea(_ id: Int, archived: Bool) async throws -> LifeArea {
        struct B: Encodable { var archived: Bool }
        return try await send("PATCH", "life-areas/\(id)", body: B(archived: archived))
    }
    public func mergeArea(_ id: Int, into target: Int) async throws {
        let _: Empty = try await send("POST", "life-areas/\(id)/merge", body: ["into": target])
    }

    // MARK: Imprevisto

    public struct Disruption: Encodable {
        public var title: String; public var lifeAreaId: Int; public var minutes: Int
        public var urgency: Urgency; public var weight: Weight
        public var `yield`: [Yield]?
        public init(title: String, lifeAreaId: Int, minutes: Int, urgency: Urgency, weight: Weight, yield: [Yield]? = nil) {
            self.title = title; self.lifeAreaId = lifeAreaId; self.minutes = minutes
            self.urgency = urgency; self.weight = weight; self.yield = yield
        }
    }
    public struct Yield: Codable, Hashable, Sendable {
        public var taskId: Int?; public var blockId: Int?
    }
    public struct Candidate: Codable, Identifiable, Hashable, Sendable {
        public var taskId: Int?; public var blockId: Int?; public var title: String
        public var weight: Weight?; public var minutes: Int
        public var id: String { "\(taskId ?? 0)-\(blockId ?? 0)" }
        public var asYield: Yield { Yield(taskId: taskId, blockId: blockId) }
    }
    public struct DisruptionPreview: Codable, Sendable {
        public var overflowMinutes: Int; public var freeBefore: Int; public var candidates: [Candidate]
    }
    public func previewDisruption(_ date: String, _ d: Disruption) async throws -> DisruptionPreview {
        try await send("POST", "day/\(date)/disruption/preview", body: d)
    }
    public func confirmDisruption(_ date: String, _ d: Disruption) async throws {
        let _: Empty = try await send("POST", "day/\(date)/disruption", body: d)
    }

    // MARK: Diário

    public func diary(_ date: String) async throws -> DiaryPage { try await get("diary/\(date)") }
    public func addDiaryBlock(_ date: String, type: DiaryBlockType, content: String) async throws -> DiaryBlock {
        struct B: Encodable { var type: DiaryBlockType; var content: String }
        return try await send("POST", "diary/\(date)/blocks", body: B(type: type, content: content))
    }
    public func updateDiaryBlock(_ id: Int, content: String? = nil, checked: Bool? = nil) async throws -> DiaryBlock {
        struct B: Encodable { var content: String?; var checked: Bool? }
        return try await send("PATCH", "diary/blocks/\(id)", body: B(content: content, checked: checked))
    }
    public func reorderDiary(_ date: String, ids: [Int]) async throws {
        struct B: Encodable { var ids: [Int] }
        let _: Empty = try await send("POST", "diary/\(date)/reorder", body: B(ids: ids))
    }
    public func deleteDiaryBlock(_ id: Int) async throws { let _: Empty = try await send("DELETE", "diary/blocks/\(id)") }
}

struct AnyEncodable: Encodable {
    let value: any Encodable
    init(_ v: any Encodable) { value = v }
    func encode(to encoder: Encoder) throws { try value.encode(to: encoder) }
}
