import XCTest
@testable import RoutimeKit

final class ModelsTests: XCTestCase {
    func testDecodesDayPayload() throws {
        let json = """
        {"date":"2026-12-22","closed":false,
         "balance":{"date":"2026-12-22","total":1440,"reserved":540,"free":900,"by_area":[{"life_area_id":1,"name":"Sono","minutes":480}]},
         "tasks":[{"id":1,"life_area_id":2,"title":"Correr","assignee":"agent","status":"todo","agent_stage":"with_agent",
                   "urgency":"today","weight":"high","estimate_minutes":60,"scheduled_for":"2026-12-22",
                   "area":{"id":2,"name":"Eu","slug":"eu","color":"#30D158","position":1,"archived":false}}],
         "blocks":[{"id":1,"date":"2026-12-22","start_time":"23:00","minutes":480,"life_area_id":1,"kind":"sleep","title":"Sono"}],
         "verification":{"next_block":null,"waiting":[]},"alerts":[],"agent_minutes":120}
        """
        let day = try APIClient.decoder().decode(DayPayload.self, from: Data(json.utf8))
        XCTAssertEqual(day.tasks.first?.agentStage, .withAgent)
        XCTAssertEqual(day.balance.byArea.first?.minutes, 480)
        XCTAssertEqual(day.blocks.first?.kind, .sleep)
    }

    func testDecodesBoardAndDiary() throws {
        let board = #"{"stages":{"verify":[{"id":3,"life_area_id":1,"title":"x","assignee":"agent","status":"todo","agent_stage":"verify"}]},"waiting_for_me":1}"#
        let b = try APIClient.decoder().decode(AgentBoard.self, from: Data(board.utf8))
        XCTAssertEqual(b.tasks(in: .verify).count, 1)
        XCTAssertEqual(b.tasks(in: .ok).count, 0)
        let page = #"{"date":"2026-12-22","closed_at":null,"blocks":[{"id":1,"position":0,"type":"todo","content":"a","checked":true,"task_id":null}]}"#
        let d = try APIClient.decoder().decode(DiaryPage.self, from: Data(page.utf8))
        XCTAssertEqual(d.blocks.first?.checked, true)
    }

    func testSampleBalanceAddsUp() {
        let blocks = SampleData.blocks(date: "2026-12-22")
        let b = SampleData.balance(for: blocks)
        XCTAssertEqual(b.reserved + b.free, 1440)
    }

    func testHm() {
        XCTAssertEqual(Dates.hm(90), "1h30")
        XCTAssertEqual(Dates.clock(45), "0:45")
        XCTAssertEqual(Dates.monday("2026-12-22"), "2026-12-21")
        XCTAssertEqual(Dates.hm(45), "45 min")
    }
}
