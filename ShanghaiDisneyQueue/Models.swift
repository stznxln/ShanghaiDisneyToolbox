import Foundation

// MARK: - Attraction

struct Attraction: Identifiable, Codable, Hashable {
    var id: String { name }
    let name: String
    let land: String
    let type: String
}

// MARK: - Queue session (currently queueing, persisted)

struct QueueSession: Codable, Hashable {
    let attraction: Attraction
    let startDate: Date
}

// MARK: - Queue record (finished queue)

struct QueueRecord: Identifiable, Codable, Hashable {
    let id: UUID
    let attractionName: String
    let land: String
    let startDate: Date
    let endDate: Date
    let duration: TimeInterval

    init(id: UUID = UUID(), attractionName: String, land: String, startDate: Date, endDate: Date, duration: TimeInterval) {
        self.id = id
        self.attractionName = attractionName
        self.land = land
        self.startDate = startDate
        self.endDate = endDate
        self.duration = duration
    }
}

// MARK: - Attraction data (Shanghai Disneyland, 18 attractions)

enum AttractionData {
    static let lands: [String] = [
        "探险岛",
        "宝藏湾",
        "梦幻世界",
        "明日世界",
        "迪士尼·皮克斯玩具总动员",
        "奇想花园"
    ]

    static let all: [Attraction] = [
        // 探险岛
        Attraction(name: "翱翔·飞越地平线", land: "探险岛", type: "飞行模拟"),
        Attraction(name: "雷鸣山漂流", land: "探险岛", type: "漂流"),
        Attraction(name: "古迹探索营", land: "探险岛", type: "绳索探险"),
        // 宝藏湾
        Attraction(name: "加勒比海盗—沉落宝藏之战", land: "宝藏湾", type: "黑暗骑乘"),
        // 梦幻世界
        Attraction(name: "七个小矮人矿山车", land: "梦幻世界", type: "过山车"),
        Attraction(name: "小飞侠天空奇遇", land: "梦幻世界", type: "黑暗骑乘"),
        Attraction(name: "小熊维尼历险记", land: "梦幻世界", type: "黑暗骑乘"),
        Attraction(name: "爱丽丝梦游仙境迷宫", land: "梦幻世界", type: "步行迷宫"),
        Attraction(name: "晶彩奇航", land: "梦幻世界", type: "乘船游览"),
        Attraction(name: "旋转疯蜜罐", land: "梦幻世界", type: "旋转杯"),
        // 明日世界
        Attraction(name: "创极速光轮", land: "明日世界", type: "过山车"),
        Attraction(name: "巴斯光年星际营救", land: "明日世界", type: "射击黑暗骑乘"),
        Attraction(name: "喷气背包飞行器", land: "明日世界", type: "飞行旋转"),
        // 迪士尼·皮克斯玩具总动员
        Attraction(name: "抱抱龙冲天赛车", land: "迪士尼·皮克斯玩具总动员", type: "旋转摇摆"),
        Attraction(name: "弹簧狗团团转", land: "迪士尼·皮克斯玩具总动员", type: "旋转"),
        Attraction(name: "胡迪牛仔嘉年华", land: "迪士尼·皮克斯玩具总动员", type: "旋转秋千"),
        // 奇想花园
        Attraction(name: "小飞象", land: "奇想花园", type: "飞行旋转"),
        Attraction(name: "幻想曲旋转木马", land: "奇想花园", type: "旋转木马")
    ]

    static func attractions(in land: String) -> [Attraction] {
        all.filter { $0.land == land }
    }
}

// MARK: - Duration formatting

enum DurationFormatter {
    /// 3661 -> "01:01:01", 90 -> "00:01:30"
    static func string(from interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    /// Short form for stats, e.g. 90 minutes -> "1小时30分", 45 seconds -> "45秒"
    static func shortString(from interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        if total < 60 { return "\(total)秒" }
        if total < 3600 {
            let minutes = total / 60
            let seconds = total % 60
            return seconds == 0 ? "\(minutes)分钟" : "\(minutes)分\(seconds)秒"
        }
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        return minutes == 0 ? "\(hours)小时" : "\(hours)小时\(minutes)分钟"
    }
}
