import XCTest
@testable import RoutimeKit

/// Roda contra um servidor Laravel real. Só executa com ROUTIME_URL, ROUTIME_EMAIL e ROUTIME_PASSWORD definidos.
final class IntegrationTests: XCTestCase {
    struct Body: Encodable {
        var name: String?; var minutes: Int?; var weekdays: [Int]?; var lifeAreaId: Int?; var note: String?
    }

    func testFullFlowAgainstServer() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let url = env["ROUTIME_URL"].flatMap(URL.init(string:)), let email = env["ROUTIME_EMAIL"], let pass = env["ROUTIME_PASSWORD"] else {
            throw XCTSkip("Sem servidor configurado")
        }
        // Entrar
        let token = try await APIClient.login(baseURL: url, email: email, password: pass, device: "teste")
        let c = APIClient(config: .init(baseURL: url, token: token))

        let areas = try await c.areas()
        let core = try XCTUnwrap(areas.first { $0.slug == "core" })
        let today = try await c.day().date

        // Tarefa minha: criar e concluir
        let mine = try await c.createTask(.init(lifeAreaId: core.id, title: "Tarefa minha", urgency: .today, weight: .medium, estimateMinutes: 30, scheduledFor: today))
        XCTAssertEqual(mine.assignee, .me)
        let done = try await c.complete(mine.id)
        XCTAssertEqual(done.status, .done)

        // Delegar e passar pelos estágios com token de agente
        let t = try await c.createTask(.init(lifeAreaId: core.id, title: "Tarefa do agente", urgency: .today, weight: .medium, estimateMinutes: 40, scheduledFor: today))
        let delegated = try await c.delegate(t.id, briefing: "Fazer X", doneCriteria: "Testes passam")
        XCTAssertEqual(delegated.agentStage, .toDelegate)

        struct AgentCreated: Decodable { var token: String }
        let created: AgentCreated = try await c.send("POST", "agents", body: Body(name: "Agente de teste"))
        let agent = APIClient(config: .init(baseURL: url, token: created.token))
        let _: RoutimeTask = try await agent.send("POST", "agent/tasks/\(t.id)/claim")
        let _: RoutimeTask = try await agent.send("POST", "agent/tasks/\(t.id)/deliver", body: Body(note: "Pronto"))

        let board = try await c.board()
        XCTAssertTrue(board.tasks(in: .verify).contains { $0.id == t.id })
        let ok = try await c.approve(t.id)
        XCTAssertEqual(ok.agentStage, .ok)

        // Devolver outra
        let r = try await c.createTask(.init(lifeAreaId: core.id, title: "Devolver", urgency: .today, weight: .low, estimateMinutes: 20, scheduledFor: today))
        _ = try await c.delegate(r.id, briefing: "Y")
        let _: RoutimeTask = try await agent.send("POST", "agent/tasks/\(r.id)/claim")
        let _: RoutimeTask = try await agent.send("POST", "agent/tasks/\(r.id)/deliver", body: Body(note: "ok"))
        let back = try await c.giveBack(r.id, reason: "Falta teste")
        XCTAssertEqual(back.agentStage, .returned)

        // Diário
        let page = try await c.diary(today)
        let block = try await c.addDiaryBlock(today, type: .text, content: "Nota de teste")
        let upd = try await c.updateDiaryBlock(block.id, content: "Nota editada")
        XCTAssertEqual(upd.content, "Nota editada")
        let page2 = try await c.diary(today)
        XCTAssertEqual(page2.blocks.count, page.blocks.count + 1)

        // Hábito
        let eu = try XCTUnwrap(areas.first { $0.slug == "eu" })
        let _: Habit = try await c.send("POST", "habits", body: Body(name: "Correr", minutes: 60, weekdays: [0, 1, 2, 3, 4, 5, 6], lifeAreaId: eu.id))
        let habits = try await c.habits()
        let h = try XCTUnwrap(habits.first)
        try await c.logHabit(h.id, date: today, status: "done")
        let week = try await c.habitsWeek()
        XCTAssertEqual(week.first?.days.count, 7)

        // Imprevisto
        let d = APIClient.Disruption(title: "Urgência", lifeAreaId: core.id, minutes: 30, urgency: .now, weight: .high)
        let preview = try await c.previewDisruption(today, d)
        XCTAssertGreaterThanOrEqual(preview.freeBefore, 0)
        try await c.confirmDisruption(today, d)

        // Leituras do dia, configurações, frutos, métricas, links
        let day = try await c.day(today)
        XCTAssertEqual(day.balance.reserved + day.balance.free, 1440)
        let settings = try await c.daySettings()
        _ = try await c.saveDaySettings(settings)
        let fruits = try await c.fruitsWeek()
        XCTAssertGreaterThanOrEqual(fruits.total, 1)
        _ = try await c.weeklyMetrics()
        _ = try await c.links()

        // Fechar o dia
        let left = day.tasks.filter { !$0.isDone && $0.assignee == .me }
        try await c.closeDay(today, leftovers: left.map { ($0.id, "tomorrow") })
    }
}
