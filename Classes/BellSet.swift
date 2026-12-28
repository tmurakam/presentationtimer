import Foundation

/// 名前を付けて保存する、ベルの時刻の組
struct BellSet: Codable, Equatable {
    var name: String

    /// ベルの時刻 (秒)
    var times: [Int]

    /// プレゼン終了時間とするベル (1〜3)
    var target: Int

    static let defaultTimes = [13 * 60, 15 * 60, 20 * 60]
    static let defaultTarget = 2

    var isValid: Bool {
        times.count == NUM_BELLS && times.allSatisfy { $0 > 0 } && (1...NUM_BELLS).contains(target)
    }

    static func defaultName(_ number: Int) -> String {
        String(format: NSLocalizedString("Set %d", comment: "default name of a bell set"), number)
    }
}
