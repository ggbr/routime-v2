import Foundation
import SwiftUI
import Observation

/// Estado do app. Sem servidor configurado, roda em modo demonstração com dados de exemplo.
@MainActor @Observable
public final class RoutimeStore {
    public var serverURL: String { didSet { UserDefaults.standard.set(serverURL, forKey: "serverURL") } }
    public var token: String { didSet { UserDefaults.standard.set(token, forKey: "token") } }

    public var areas: [LifeArea] = SampleData.areas.sorted { RoutimeStore.rank($0.slug) < RoutimeStore.rank($1.slug) }
    public var day: DayPayload
    public var diary: [DiaryBlock] = SampleData.diary
    public var habits: [Habit] = SampleData.habits
    public var board: AgentBoard?
    public var metrics: [WeeklyMetric] = SampleData.metrics
    public var links: [QuickLink] = SampleData.links
    public var error: String?
    public var isLoading = false
    public var diaryDate: String = Dates.string()
    public var focusTaskId: Int?
    public var reminder: String { didSet { UserDefaults.standard.set(reminder, forKey: "reminder") } }
    public var weekPlan: [DayLoad] = []
    public var weekTasksByDay: [String: [RoutimeTask]] = [:]
    public var similar: SimilarNote? = SimilarNote(date: Dates.shift(Dates.string(), days: -7), reason: "mesma terça, há 1 semana", excerpt: "Urgência da Persona pelo WhatsApp logo cedo")
    public var closures: [ClosureRow] = SampleData.closures
    public var diaryTimes: [String: String] { didSet { UserDefaults.standard.set(diaryTimes, forKey: "diaryTimes") } }
    public var biometricLock: Bool { didSet { UserDefaults.standard.set(biometricLock, forKey: "biometricLock") } }
    public var locked = false
    public var section: AppSection = AppSection.launch
    public var showQuickCapture = false
    public var showPalette = false
    public var vault: [VaultItem] = []
    public var agents: [AgentInfo] = []
    public var searchHits: [DiaryHit] = []
    public var habitsWeek: [HabitWeekRow] = SampleData.habitsWeek
    public var fruits: FruitsWeek = SampleData.fruits
    public var daySettings = DaySettings(sleepStart: "22:30", sleepMinutes: 480, workLimitMinutes: 390, verificationSlots: ["11:00", "16:00"], verificationMinutes: 30)
    /// Aparência: escuro por padrão ("dark"), "light" ou "system".
    public var appearance: String { didSet { UserDefaults.standard.set(appearance, forKey: "appearance") } }
    public var colorScheme: ColorScheme? { appearance == "light" ? .light : appearance == "system" ? nil : .dark }
    public var demoChosen: Bool { didSet { UserDefaults.standard.set(demoChosen, forKey: "demoChosen") } }
    public var needsEntry: Bool { client == nil && !demoChosen }

    public let today = Dates.string()

    public var isDemo: Bool { client == nil }

    public var client: APIClient? {
        guard !token.isEmpty, let url = URL(string: serverURL), url.host != nil else { return nil }
        return APIClient(config: .init(baseURL: url, token: token))
    }

    public init() {
        let d = UserDefaults.standard
        serverURL = d.string(forKey: "serverURL") ?? ""
        token = d.string(forKey: "token") ?? ""
        demoChosen = d.bool(forKey: "demoChosen")
        appearance = d.string(forKey: "appearance") ?? "dark"
        biometricLock = d.bool(forKey: "biometricLock")
        reminder = d.string(forKey: "reminder") ?? ""
        diaryTimes = (d.dictionary(forKey: "diaryTimes") as? [String: String]) ?? [:]
        locked = d.bool(forKey: "biometricLock")
        let date = Dates.string()
        let blocks = SampleData.blocks(date: date)
        day = DayPayload(date: date, closed: false, balance: SampleData.balance(for: blocks),
                         tasks: SampleData.tasks(date: date), blocks: blocks,
                         verification: nil, alerts: [], agentMinutes: 130)
        if diaryTimes.isEmpty { let t = Dates.string(); diaryTimes = ["\(t)#1": "08:47", "\(t)#2": "09:12", "\(t)#3": "09:30", "\(t)#4": "09:40", "\(t)#5": "10:05", "\(t)#6": "10:12"] }
    }

    /// Ordem fixa dos papéis em todas as telas: Core, Persona, Igreja, Casa, Eu e Sono por último.
    public static func rank(_ slug: String) -> Int { ["core", "persona", "igreja", "casa", "eu", "sono"].firstIndex(of: slug) ?? 99 }

    private func orderedMetrics(_ list: [WeeklyMetric]) -> [WeeklyMetric] {
        let sleepId = areas.first(where: { $0.slug == "sono" })?.id
        func rank(_ m: WeeklyMetric) -> Int { Self.rank(areas.first(where: { $0.id == m.lifeAreaId })?.slug ?? "") }
        return list.filter { $0.lifeAreaId != sleepId }.sorted { rank($0) < rank($1) }
    }

    public func area(_ id: Int) -> LifeArea? { areas.first { $0.id == id } }

    // MARK: Carregar

    public func refresh() async {
        guard let client else { return }
        isLoading = true; defer { isLoading = false }
        do {
            async let a = client.areas()
            async let d = client.day(today)
            async let l = client.links()
            areas = (try await a).sorted { Self.rank($0.slug) < Self.rank($1.slug) }
            day = try await d
            links = (try? await l) ?? links
            diary = (try? await client.diary(today).blocks) ?? diary
            await seedDiarySections()
            habits = (try? await client.habits()) ?? habits
            board = try? await client.board()
            metrics = orderedMetrics((try? await client.weeklyMetrics()) ?? metrics)
            habitsWeek = (try? await client.habitsWeek()) ?? habitsWeek
            similar = try? await client.similarNote(today)
            let from = Dates.shift(today, days: -60)
            closures = (try? await client.closures(from: from, to: today)) ?? closures
            fruits = (try? await client.fruitsWeek()) ?? fruits
            daySettings = (try? await client.daySettings()) ?? daySettings
            Notifier.shared.scheduleVerification(slots: daySettings.verificationSlots)
            publishSnapshot()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    public func previewDisruption(_ d: APIClient.Disruption) async -> APIClient.DisruptionPreview? {
        if let client {
            do { return try await client.previewDisruption(day.date, d) } catch { self.error = error.localizedDescription; return nil }
        }
        // Demonstração: cede o que tem menor peso até caber.
        let overflow = max(0, d.minutes - day.balance.free)
        let cands = myTasks.filter { !$0.isDone }.sorted { ($0.weight == .low ? 0 : $0.weight == .medium ? 1 : 2) < ($1.weight == .low ? 0 : $1.weight == .medium ? 1 : 2) }
            .map { APIClient.Candidate(taskId: $0.id, blockId: nil, title: $0.title, weight: $0.weight, minutes: $0.minutes) }
        return .init(overflowMinutes: overflow, freeBefore: day.balance.free, candidates: cands)
    }

    public func confirmDisruption(_ d: APIClient.Disruption) async {
        if let client {
            do { try await client.confirmDisruption(day.date, d); await refresh() } catch { self.error = error.localizedDescription }
        } else {
            let id = (day.tasks.map(\.id).max() ?? 0) + 1
            day.tasks.removeAll { t in d.yield?.contains { $0.taskId == t.id } == true }
            day.tasks.append(.init(id: id, lifeAreaId: d.lifeAreaId, area: area(d.lifeAreaId), title: d.title, urgency: d.urgency,
                                   weight: d.weight, estimateMinutes: d.minutes, scheduledFor: day.date))
        }
    }

    public func saveSettings() async {
        guard let client else { return }
        do { daySettings = try await client.saveDaySettings(daySettings); await refresh() }
        catch { self.error = error.localizedDescription }
    }

    // MARK: Hábitos, links, cofre, agentes, busca

    public func addHabit(_ h: APIClient.NewHabit) async {
        guard let client else { return }
        do { _ = try await client.createHabit(h); await refresh() } catch { self.error = error.localizedDescription }
    }

    public func addLink(title: String, url: String) async {
        if let client {
            do { _ = try await client.addLink(title: title, url: url); links = try await client.links() } catch { self.error = error.localizedDescription }
        } else {
            links.append(.init(id: (links.map(\.id).max() ?? 0) + 1, title: title, url: url))
        }
    }

    public func deleteLink(_ link: QuickLink) async {
        links.removeAll { $0.id == link.id }
        if let client { try? await client.deleteLink(link.id) }
    }

    public func loadVault() async {
        guard let client else { return }
        vault = (try? await client.vault()) ?? vault
    }

    public func reveal(_ item: VaultItem) async -> String? {
        guard let client else { return nil }
        return try? await client.reveal(item.id)
    }

    public func loadAgents() async {
        guard let client else { return }
        agents = (try? await client.agents()) ?? agents
    }

    /// Cria um token de agente; ele só é mostrado uma vez.
    public func createAgent(name: String) async -> String? {
        guard let client else { return nil }
        do { let c = try await client.createAgent(name: name); await loadAgents(); return c.token }
        catch { self.error = error.localizedDescription; return nil }
    }

    public func revokeAgent(_ a: AgentInfo) async {
        agents.removeAll { $0.id == a.id }
        if let client { try? await client.revokeAgent(a.id) }
    }

    public func searchDiary(_ q: String) async {
        guard let client, !q.isEmpty else { searchHits = []; return }
        searchHits = (try? await client.searchDiary(q)) ?? []
    }

    // MARK: Papéis

    public func addArea(name: String, color: String) async {
        if let client {
            do { _ = try await client.createArea(name: name, color: color); await refresh() } catch { self.error = error.localizedDescription }
        } else {
            let id = (areas.map(\.id).max() ?? 0) + 1
            areas.append(.init(id: id, name: name, slug: name.lowercased(), color: color, position: areas.count))
        }
    }

    public func renameArea(_ area: LifeArea, to name: String) async {
        if let i = areas.firstIndex(where: { $0.id == area.id }) { areas[i].name = name }
        if let client { do { _ = try await client.renameArea(area.id, name: name) } catch { self.error = error.localizedDescription } }
    }

    public func archiveArea(_ area: LifeArea) async {
        if let i = areas.firstIndex(where: { $0.id == area.id }) { areas[i].archived = true }
        if let client { do { _ = try await client.archiveArea(area.id, archived: true) } catch { self.error = error.localizedDescription } }
    }

    public func mergeArea(_ area: LifeArea, into target: LifeArea) async {
        if let client {
            do { try await client.mergeArea(area.id, into: target.id); await refresh() } catch { self.error = error.localizedDescription }
        } else {
            for i in day.tasks.indices where day.tasks[i].lifeAreaId == area.id { day.tasks[i].lifeAreaId = target.id; day.tasks[i].area = target }
            if let i = areas.firstIndex(where: { $0.id == area.id }) { areas[i].archived = true }
        }
    }

    public func unlock() async { if await Biometrics.unlock() { locked = false } }

    public var focusTask: RoutimeTask? { myTasks.first { $0.id == focusTaskId } ?? myTasks.first { !$0.isDone } }

    public func publishSnapshot() {
        SharedSnapshot(freeMinutes: day.balance.free,
                       nextTasks: myTasks.filter { !$0.isDone }.prefix(3).map(\.title),
                       verifyCount: agentTasks(in: .verify).count).save()
    }

    // MARK: Tarefas

    public var myTasks: [RoutimeTask] { day.tasks.filter { $0.assignee == .me } }
    public var agentTasks: [RoutimeTask] { day.tasks.filter { $0.assignee == .agent } }

    public func toggle(_ task: RoutimeTask) async {
        if let client {
            do { _ = task.isDone ? try await client.reopen(task.id) : try await client.complete(task.id); await refresh() }
            catch { self.error = error.localizedDescription }
        } else if let i = day.tasks.firstIndex(where: { $0.id == task.id }) {
            day.tasks[i].status = task.isDone ? .todo : .done
        }
    }

    public func addTask(title: String, areaId: Int, minutes: Int, weight: Weight, urgency: Urgency) async {
        if let client {
            do {
                _ = try await client.createTask(.init(lifeAreaId: areaId, title: title, urgency: urgency, weight: weight,
                                                      estimateMinutes: minutes, scheduledFor: today))
                await refresh()
            } catch { self.error = error.localizedDescription }
        } else {
            let id = (day.tasks.map(\.id).max() ?? 0) + 1
            day.tasks.append(.init(id: id, lifeAreaId: areaId, area: area(areaId), title: title, urgency: urgency,
                                   weight: weight, estimateMinutes: minutes, scheduledFor: today))
        }
    }

    public func delegate(_ task: RoutimeTask, briefing: String) async {
        guard let client else {
            if let i = day.tasks.firstIndex(where: { $0.id == task.id }) {
                day.tasks[i].assignee = .agent; day.tasks[i].agentStage = .toDelegate
            }
            return
        }
        do { _ = try await client.delegate(task.id, briefing: briefing); await refresh() }
        catch { self.error = error.localizedDescription }
    }

    public func approve(_ task: RoutimeTask) async {
        if let client {
            do { _ = try await client.approve(task.id); await refresh() } catch { self.error = error.localizedDescription }
        } else if let i = day.tasks.firstIndex(where: { $0.id == task.id }) {
            day.tasks[i].agentStage = .ok; day.tasks[i].status = .done
        }
    }

    public func giveBack(_ task: RoutimeTask, reason: String) async {
        if let client {
            do { _ = try await client.giveBack(task.id, reason: reason); await refresh() } catch { self.error = error.localizedDescription }
        } else if let i = day.tasks.firstIndex(where: { $0.id == task.id }) {
            day.tasks[i].agentStage = .returned
        }
    }

    // MARK: Hábitos e fechar o dia

    public func logHabit(_ habit: Habit, status: String) async {
        guard let client else { return }
        do { try await client.logHabit(habit.id, date: today, status: status); await refresh() }
        catch { self.error = error.localizedDescription }
    }

    /// Fecha o dia: o que sobrou vai para amanhã, para a semana ou é descartado.
    public func closeDay(leftovers: [(taskId: Int, action: String)]) async {
        if let client {
            do { try await client.closeDay(today, leftovers: leftovers); await refresh() }
            catch { self.error = error.localizedDescription }
        } else {
            day.closed = true
        }
    }

    // MARK: Diário

    public static let diarySections = ["O que importa hoje", "Diário", "Ideias soltas"]

    /// Insere o bloco no fim da seção indicada (as seções são títulos do diário).
    public func addDiaryBlock(_ type: DiaryBlockType = .text, content: String = "", section: String? = nil) async {
        var block: DiaryBlock
        if let client {
            do { block = try await client.addDiaryBlock(diaryDate, type: type, content: content) }
            catch { self.error = error.localizedDescription; return }
        } else {
            block = DiaryBlock(id: (diary.map(\.id).max() ?? 0) + 1, position: diary.count, type: type, content: content)
        }
        stamp(block.id)
        // Posição: logo antes do próximo título depois do título da seção.
        var at = diary.count
        if let section, let h = diary.firstIndex(where: { $0.type == .heading && $0.content == section }) {
            at = diary[(h + 1)...].firstIndex(where: { $0.type == .heading && Self.diarySections.contains($0.content ?? "") }) ?? diary.count
        }
        diary.insert(block, at: at)
        if let client, at != diary.count - 1 { try? await client.reorderDiary(diaryDate, ids: diary.map(\.id)) }
    }

    /// Cria os três títulos num diário vazio.
    public func seedDiarySections() async {
        guard diary.isEmpty, let client else { return }
        for name in Self.diarySections {
            if let b = try? await client.addDiaryBlock(diaryDate, type: .heading, content: name) { diary.append(b) }
        }
    }

    private func stamp(_ id: Int) {
        let f = DateFormatter(); f.dateFormat = "HH:mm"
        diaryTimes["\(diaryDate)#\(id)"] = f.string(from: .now)
    }

    public func diaryTime(_ b: DiaryBlock) -> String? { diaryTimes["\(diaryDate)#\(b.id)"] }

    /// Dia anterior ou seguinte do diário.
    public func shiftDiary(_ days: Int) async {
        diaryDate = Dates.shift(diaryDate, days: days)
        if let client { diary = (try? await client.diary(diaryDate).blocks) ?? [] }
        else if diaryDate != today { diary = [] } else { diary = SampleData.diary }
    }

    /// Tarefas do dia (só as de hoje vêm do servidor; os outros dias ficam vazios até haver endpoint de semana).
    public func weekTasks(on date: String) -> [RoutimeTask] { weekTasksByDay[date] ?? [] }

    /// Arrasta uma tarefa para outro dia da semana.
    public func moveTask(_ id: Int, to date: String) async {
        for (d, list) in weekTasksByDay {
            if let t = list.first(where: { $0.id == id }), d != date {
                weekTasksByDay[d]?.removeAll { $0.id == id }
                var moved = t; moved.scheduledFor = date
                weekTasksByDay[date, default: []].append(moved)
                if let i = day.tasks.firstIndex(where: { $0.id == id }) { day.tasks[i].scheduledFor = date }
                break
            }
        }
        if let client { do { try await client.moveTask(id, to: date); await loadWeekPlan() } catch { self.error = error.localizedDescription } }
        else { recomputeDemoPlan() }
    }

    private func recomputeDemoPlan() {
        weekPlan = weekPlan.map { var d = $0; d.planned = (weekTasksByDay[d.date] ?? []).reduce(0) { $0 + $1.minutes }; return d }
    }

    public func loadWeekPlan() async {
        let monday = Dates.monday(today)
        var rows: [DayLoad] = []
        var byDay: [String: [RoutimeTask]] = [:]
        for i in 0..<7 {
            let d = Dates.shift(monday, days: i)
            if let client, let list = try? await client.tasks(on: d) {
                let mine = list.filter { $0.assignee == .me }
                byDay[d] = mine
                rows.append(.init(date: d, planned: mine.reduce(0) { $0 + $1.minutes }, limit: daySettings.workLimitMinutes))
            } else {
                rows.append(.init(date: d, planned: 0, limit: daySettings.workLimitMinutes))
            }
        }
        if client == nil && weekTasksByDay.isEmpty {
            // Demonstração: terça igual à Hoje; quarta acima do limite, para aparecer o aviso.
            func t(_ id: Int, _ title: String, _ area: Int, _ m: Int, _ d: String) -> RoutimeTask {
                RoutimeTask(id: id, lifeAreaId: area, area: SampleData.area(area), title: title, estimateMinutes: m, scheduledFor: d)
            }
            let wed = Dates.shift(monday, days: 2)
            byDay[today] = day.tasks.filter { $0.assignee == .me }
            byDay[monday] = [t(101, "Planejar a semana", 2, 45, monday)]
            byDay[wed] = [t(102, "Fechar relatório mensal", 3, 150, wed), t(103, "Reunião com cliente", 4, 120, wed), t(104, "Aula da EBD", 6, 150, wed)]
            weekTasksByDay = byDay
            weekPlan = rows; recomputeDemoPlan()
            return
        }
        if client == nil { weekPlan = rows; recomputeDemoPlan(); return }
        weekTasksByDay = byDay
        weekPlan = rows
    }

    public func saveDiaryBlock(_ block: DiaryBlock) async {
        guard let client else { return }
        do { _ = try await client.updateDiaryBlock(block.id, content: block.content, checked: block.checked) }
        catch { self.error = error.localizedDescription }
    }

    public func deleteDiaryBlock(_ block: DiaryBlock) async {
        diary.removeAll { $0.id == block.id }
        if let client { try? await client.deleteDiaryBlock(block.id) }
    }

    // MARK: Agrupamentos

    /// Tarefas de agente agrupadas por etapa, na ordem do quadro.
    public func agentTasks(in stage: AgentStage) -> [RoutimeTask] {
        if let board { return board.tasks(in: stage) }
        return agentTasks.filter { $0.agentStage == stage }
    }
}
