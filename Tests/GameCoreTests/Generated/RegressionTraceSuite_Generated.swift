import Foundation
import XCTest
@testable import GameCore

final class RegressionTraceSuite_Generated: XCTestCase {
    private func runFixture(_ name: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let path = "/Users/Abe/Documents/42 Dominoes App/Tests/GameCoreTests/RegressionTraces/\(name)"
        guard FileManager.default.fileExists(atPath: path) else {
            throw XCTSkip("Missing regression fixture `\(name)`. Add it to `Tests/GameCoreTests/RegressionTraces/`.")
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        let trace = try JSONDecoder().decode(GameTrace.self, from: data)
        let engine = GameEngine()
        let final = try trace.replay(using: engine)
        if case .playing = final.phase {
            GauntletSupport.assertLegalPlayInvariants(state: final, file: file, line: line)
        }
    }

    func test_reg_0001() throws { try runFixture("reg_0001.json") }
    func test_reg_0002() throws { try runFixture("reg_0002.json") }
    func test_reg_0003() throws { try runFixture("reg_0003.json") }
    func test_reg_0004() throws { try runFixture("reg_0004.json") }
    func test_reg_0005() throws { try runFixture("reg_0005.json") }
    func test_reg_0006() throws { try runFixture("reg_0006.json") }
    func test_reg_0007() throws { try runFixture("reg_0007.json") }
    func test_reg_0008() throws { try runFixture("reg_0008.json") }
    func test_reg_0009() throws { try runFixture("reg_0009.json") }
    func test_reg_0010() throws { try runFixture("reg_0010.json") }
    func test_reg_0011() throws { try runFixture("reg_0011.json") }
    func test_reg_0012() throws { try runFixture("reg_0012.json") }
    func test_reg_0013() throws { try runFixture("reg_0013.json") }
    func test_reg_0014() throws { try runFixture("reg_0014.json") }
    func test_reg_0015() throws { try runFixture("reg_0015.json") }
    func test_reg_0016() throws { try runFixture("reg_0016.json") }
    func test_reg_0017() throws { try runFixture("reg_0017.json") }
    func test_reg_0018() throws { try runFixture("reg_0018.json") }
    func test_reg_0019() throws { try runFixture("reg_0019.json") }
    func test_reg_0020() throws { try runFixture("reg_0020.json") }
    func test_reg_0021() throws { try runFixture("reg_0021.json") }
    func test_reg_0022() throws { try runFixture("reg_0022.json") }
    func test_reg_0023() throws { try runFixture("reg_0023.json") }
    func test_reg_0024() throws { try runFixture("reg_0024.json") }
    func test_reg_0025() throws { try runFixture("reg_0025.json") }
    func test_reg_0026() throws { try runFixture("reg_0026.json") }
    func test_reg_0027() throws { try runFixture("reg_0027.json") }
    func test_reg_0028() throws { try runFixture("reg_0028.json") }
    func test_reg_0029() throws { try runFixture("reg_0029.json") }
    func test_reg_0030() throws { try runFixture("reg_0030.json") }
    func test_reg_0031() throws { try runFixture("reg_0031.json") }
    func test_reg_0032() throws { try runFixture("reg_0032.json") }
    func test_reg_0033() throws { try runFixture("reg_0033.json") }
    func test_reg_0034() throws { try runFixture("reg_0034.json") }
    func test_reg_0035() throws { try runFixture("reg_0035.json") }
    func test_reg_0036() throws { try runFixture("reg_0036.json") }
    func test_reg_0037() throws { try runFixture("reg_0037.json") }
    func test_reg_0038() throws { try runFixture("reg_0038.json") }
    func test_reg_0039() throws { try runFixture("reg_0039.json") }
    func test_reg_0040() throws { try runFixture("reg_0040.json") }
    func test_reg_0041() throws { try runFixture("reg_0041.json") }
    func test_reg_0042() throws { try runFixture("reg_0042.json") }
    func test_reg_0043() throws { try runFixture("reg_0043.json") }
    func test_reg_0044() throws { try runFixture("reg_0044.json") }
    func test_reg_0045() throws { try runFixture("reg_0045.json") }
    func test_reg_0046() throws { try runFixture("reg_0046.json") }
    func test_reg_0047() throws { try runFixture("reg_0047.json") }
    func test_reg_0048() throws { try runFixture("reg_0048.json") }
    func test_reg_0049() throws { try runFixture("reg_0049.json") }
    func test_reg_0050() throws { try runFixture("reg_0050.json") }
    func test_reg_0051() throws { try runFixture("reg_0051.json") }
    func test_reg_0052() throws { try runFixture("reg_0052.json") }
    func test_reg_0053() throws { try runFixture("reg_0053.json") }
    func test_reg_0054() throws { try runFixture("reg_0054.json") }
    func test_reg_0055() throws { try runFixture("reg_0055.json") }
    func test_reg_0056() throws { try runFixture("reg_0056.json") }
    func test_reg_0057() throws { try runFixture("reg_0057.json") }
    func test_reg_0058() throws { try runFixture("reg_0058.json") }
    func test_reg_0059() throws { try runFixture("reg_0059.json") }
    func test_reg_0060() throws { try runFixture("reg_0060.json") }
    func test_reg_0061() throws { try runFixture("reg_0061.json") }
    func test_reg_0062() throws { try runFixture("reg_0062.json") }
    func test_reg_0063() throws { try runFixture("reg_0063.json") }
    func test_reg_0064() throws { try runFixture("reg_0064.json") }
    func test_reg_0065() throws { try runFixture("reg_0065.json") }
    func test_reg_0066() throws { try runFixture("reg_0066.json") }
    func test_reg_0067() throws { try runFixture("reg_0067.json") }
    func test_reg_0068() throws { try runFixture("reg_0068.json") }
    func test_reg_0069() throws { try runFixture("reg_0069.json") }
    func test_reg_0070() throws { try runFixture("reg_0070.json") }
    func test_reg_0071() throws { try runFixture("reg_0071.json") }
    func test_reg_0072() throws { try runFixture("reg_0072.json") }
    func test_reg_0073() throws { try runFixture("reg_0073.json") }
    func test_reg_0074() throws { try runFixture("reg_0074.json") }
    func test_reg_0075() throws { try runFixture("reg_0075.json") }
    func test_reg_0076() throws { try runFixture("reg_0076.json") }
    func test_reg_0077() throws { try runFixture("reg_0077.json") }
    func test_reg_0078() throws { try runFixture("reg_0078.json") }
    func test_reg_0079() throws { try runFixture("reg_0079.json") }
    func test_reg_0080() throws { try runFixture("reg_0080.json") }
    func test_reg_0081() throws { try runFixture("reg_0081.json") }
    func test_reg_0082() throws { try runFixture("reg_0082.json") }
    func test_reg_0083() throws { try runFixture("reg_0083.json") }
    func test_reg_0084() throws { try runFixture("reg_0084.json") }
    func test_reg_0085() throws { try runFixture("reg_0085.json") }
    func test_reg_0086() throws { try runFixture("reg_0086.json") }
    func test_reg_0087() throws { try runFixture("reg_0087.json") }
    func test_reg_0088() throws { try runFixture("reg_0088.json") }
    func test_reg_0089() throws { try runFixture("reg_0089.json") }
    func test_reg_0090() throws { try runFixture("reg_0090.json") }
    func test_reg_0091() throws { try runFixture("reg_0091.json") }
    func test_reg_0092() throws { try runFixture("reg_0092.json") }
    func test_reg_0093() throws { try runFixture("reg_0093.json") }
    func test_reg_0094() throws { try runFixture("reg_0094.json") }
    func test_reg_0095() throws { try runFixture("reg_0095.json") }
    func test_reg_0096() throws { try runFixture("reg_0096.json") }
    func test_reg_0097() throws { try runFixture("reg_0097.json") }
    func test_reg_0098() throws { try runFixture("reg_0098.json") }
    func test_reg_0099() throws { try runFixture("reg_0099.json") }
    func test_reg_0100() throws { try runFixture("reg_0100.json") }
}

