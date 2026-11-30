import Foundation

// MARK: - Attraction

struct Attraction: Identifiable, Codable, Hashable {
    var id: String { name }
    let name: String
    let land: String
    let type: String
    /// e.g. "102cm+", "122cm+", "无身高要求"
    let heightRequirement: String
    /// 温和 / 中等 / 刺激
    let thrill: String
    /// 游玩时长（分钟，不含排队）
    let durationMinutes: Int

    init(
        name: String,
        land: String,
        type: String,
        heightRequirement: String = "无身高要求",
        thrill: String = "温和",
        durationMinutes: Int = 3
    ) {
        self.name = name
        self.land = land
        self.type = type
        self.heightRequirement = heightRequirement
        self.thrill = thrill
        self.durationMinutes = durationMinutes
    }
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
    /// Which trip this record belongs to; nil = recorded before trips existed (shows under 全部 only).
    var tripId: UUID?

    init(id: UUID = UUID(), attractionName: String, land: String, startDate: Date, endDate: Date, duration: TimeInterval, tripId: UUID? = nil) {
        self.id = id
        self.attractionName = attractionName
        self.land = land
        self.startDate = startDate
        self.endDate = endDate
        self.duration = duration
        self.tripId = tripId
    }
}

// MARK: - Check-in (collection: one per attraction PER TRIP, re-check-in updates it)

struct Checkin: Identifiable, Codable, Hashable {
    let id: UUID
    let attractionName: String
    let land: String
    var date: Date
    var note: String
    /// File name under Documents/CheckinPhotos, nil when no photo.
    var photoFilename: String?
    /// Which trip this check-in belongs to; nil = created before trips existed.
    var tripId: UUID?

    init(
        id: UUID = UUID(),
        attractionName: String,
        land: String,
        date: Date = Date(),
        note: String = "",
        photoFilename: String? = nil,
        tripId: UUID? = nil
    ) {
        self.id = id
        self.attractionName = attractionName
        self.land = land
        self.date = date
        self.note = note
        self.photoFilename = photoFilename
        self.tripId = tripId
    }
}

// MARK: - Expense

enum ExpenseCategory: String, CaseIterable, Codable {
    case food = "餐饮"
    case ticket = "门票"
    case souvenir = "纪念品"
    case transport = "交通"
    case hotel = "住宿"
    case other = "其他"
}

struct Expense: Identifiable, Codable, Hashable {
    let id: UUID
    var amount: Double
    var category: ExpenseCategory
    /// e.g. "漫月轩" — free text when the user picks 自定义.
    var locationName: String
    /// 餐厅 / 商店 / 项目 / 酒店 / 交通 / 其他
    var locationType: String
    var date: Date
    var note: String
    /// File name under Documents/ExpensePhotos, nil when no photo.
    var photoFilename: String?
    /// Which trip this expense belongs to; nil = recorded before trips existed.
    var tripId: UUID?

    init(
        id: UUID = UUID(),
        amount: Double,
        category: ExpenseCategory,
        locationName: String,
        locationType: String,
        date: Date = Date(),
        note: String = "",
        photoFilename: String? = nil,
        tripId: UUID? = nil
    ) {
        self.id = id
        self.amount = amount
        self.category = category
        self.locationName = locationName
        self.locationType = locationType
        self.date = date
        self.note = note
        self.photoFilename = photoFilename
        self.tripId = tripId
    }
}

// MARK: - Plan (today's plan + packing checklist)

struct PlanItem: Identifiable, Codable, Hashable {
    let id: UUID
    let attractionName: String
    let land: String
    var done: Bool
    /// Which trip this plan item belongs to; nil = created before trips existed.
    var tripId: UUID?

    init(id: UUID = UUID(), attractionName: String, land: String, done: Bool = false, tripId: UUID? = nil) {
        self.id = id
        self.attractionName = attractionName
        self.land = land
        self.done = done
        self.tripId = tripId
    }
}

struct ChecklistItem: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var done: Bool
    /// Which trip this checklist item belongs to; nil = created before trips existed.
    var tripId: UUID?

    init(id: UUID = UUID(), title: String, done: Bool = false, tripId: UUID? = nil) {
        self.id = id
        self.title = title
        self.done = done
        self.tripId = tripId
    }
}

// MARK: - Trip (multi-trip support)

enum TicketKind: String, CaseIterable, Codable {
    case dayTicket = "日票"
    case annualPass = "年卡"
}

struct Trip: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var startDate: Date
    var endDate: Date?
    var ticketKind: TicketKind
    /// Linked annual pass id when ticketKind is 年卡; nil = not linked yet.
    var passId: UUID?
    var budget: Double
    var note: String

    init(
        id: UUID = UUID(),
        name: String,
        startDate: Date,
        endDate: Date? = nil,
        ticketKind: TicketKind = .dayTicket,
        passId: UUID? = nil,
        budget: Double = 2000,
        note: String = ""
    ) {
        self.id = id
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.ticketKind = ticketKind
        self.passId = passId
        self.budget = budget
        self.note = note
    }
}

// MARK: - Annual pass (optional — day-ticket trips don't need one)

struct AnnualPass: Identifiable, Codable, Hashable {
    let id: UUID
    /// e.g. 幻彩珍珠卡 / 星光宝石卡 / 无限钻石卡 / 自定义名称
    var typeName: String
    var isCustom: Bool
    var price: Double
    var startDate: Date
    var endDate: Date
    var holderName: String
    var note: String

    init(
        id: UUID = UUID(),
        typeName: String,
        isCustom: Bool = false,
        price: Double,
        startDate: Date,
        endDate: Date,
        holderName: String = "",
        note: String = ""
    ) {
        self.id = id
        self.typeName = typeName
        self.isCustom = isCustom
        self.price = price
        self.startDate = startDate
        self.endDate = endDate
        self.holderName = holderName
        self.note = note
    }
}

struct PassVisit: Identifiable, Codable, Hashable {
    let id: UUID
    let passId: UUID
    var date: Date
    var note: String

    init(id: UUID = UUID(), passId: UUID, date: Date = Date(), note: String = "") {
        self.id = id
        self.passId = passId
        self.date = date
        self.note = note
    }
}

/// Annual-pass type presets. Prices are reference values — the user can
/// edit the price when adding a pass (the add sheet says so).
enum PassTypePreset {
    struct Preset {
        let name: String
        let price: Double
        let note: String
    }

    static let presets: [Preset] = [
        Preset(name: "幻彩珍珠卡", price: 1399, note: "全年不少于 200 天可预约入园"),
        Preset(name: "星光宝石卡", price: 2759, note: "全年不少于 330 天可预约入园"),
        Preset(name: "无限钻石卡", price: 4399, note: "全年 365 天可预约入园")
    ]

    /// Reference single-day ticket price, used only for the 回本 hint.
    static let referenceDayTicketPrice: Double = 475
}

// MARK: - Attraction data (Shanghai Disneyland, 18 attractions)
//
// Height / thrill / duration are best-effort plausible values, not official
// data — verify on site if it matters (e.g. height limits at the entrance).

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
        Attraction(name: "翱翔·飞越地平线", land: "探险岛", type: "飞行模拟", heightRequirement: "102cm+", thrill: "刺激", durationMinutes: 8),
        Attraction(name: "雷鸣山漂流", land: "探险岛", type: "漂流", heightRequirement: "107cm+", thrill: "刺激", durationMinutes: 8),
        Attraction(name: "古迹探索营", land: "探险岛", type: "绳索探险", heightRequirement: "无身高要求", thrill: "中等", durationMinutes: 20),
        // 宝藏湾
        Attraction(name: "加勒比海盗—沉落宝藏之战", land: "宝藏湾", type: "黑暗骑乘", heightRequirement: "无身高要求", thrill: "温和", durationMinutes: 8),
        // 梦幻世界
        Attraction(name: "七个小矮人矿山车", land: "梦幻世界", type: "过山车", heightRequirement: "97cm+", thrill: "刺激", durationMinutes: 3),
        Attraction(name: "小飞侠天空奇遇", land: "梦幻世界", type: "黑暗骑乘", heightRequirement: "无身高要求", thrill: "温和", durationMinutes: 3),
        Attraction(name: "小熊维尼历险记", land: "梦幻世界", type: "黑暗骑乘", heightRequirement: "无身高要求", thrill: "温和", durationMinutes: 4),
        Attraction(name: "爱丽丝梦游仙境迷宫", land: "梦幻世界", type: "步行迷宫", heightRequirement: "无身高要求", thrill: "温和", durationMinutes: 15),
        Attraction(name: "晶彩奇航", land: "梦幻世界", type: "乘船游览", heightRequirement: "无身高要求", thrill: "温和", durationMinutes: 9),
        Attraction(name: "旋转疯蜜罐", land: "梦幻世界", type: "旋转杯", heightRequirement: "无身高要求", thrill: "温和", durationMinutes: 2),
        // 明日世界
        Attraction(name: "创极速光轮", land: "明日世界", type: "过山车", heightRequirement: "122cm+", thrill: "刺激", durationMinutes: 2),
        Attraction(name: "巴斯光年星际营救", land: "明日世界", type: "射击黑暗骑乘", heightRequirement: "无身高要求", thrill: "中等", durationMinutes: 5),
        Attraction(name: "喷气背包飞行器", land: "明日世界", type: "飞行旋转", heightRequirement: "112cm+", thrill: "中等", durationMinutes: 2),
        // 迪士尼·皮克斯玩具总动员
        Attraction(name: "抱抱龙冲天赛车", land: "迪士尼·皮克斯玩具总动员", type: "旋转摇摆", heightRequirement: "120cm+", thrill: "刺激", durationMinutes: 1),
        Attraction(name: "弹簧狗团团转", land: "迪士尼·皮克斯玩具总动员", type: "旋转", heightRequirement: "无身高要求", thrill: "温和", durationMinutes: 2),
        Attraction(name: "胡迪牛仔嘉年华", land: "迪士尼·皮克斯玩具总动员", type: "旋转秋千", heightRequirement: "120cm+", thrill: "中等", durationMinutes: 2),
        // 奇想花园
        Attraction(name: "小飞象", land: "奇想花园", type: "飞行旋转", heightRequirement: "无身高要求", thrill: "温和", durationMinutes: 2),
        Attraction(name: "幻想曲旋转木马", land: "奇想花园", type: "旋转木马", heightRequirement: "无身高要求", thrill: "温和", durationMinutes: 2)
    ]

    static func attractions(in land: String) -> [Attraction] {
        all.filter { $0.land == land }
    }
}

// MARK: - Spend locations (presets for the expense location picker)

enum SpendLocations {
    static let locationTypes: [String] = ["餐厅", "商店", "项目", "酒店", "交通", "其他"]

    static let restaurants: [String] = [
        "米奇大街·米奇好伙伴美味集市",
        "漫月轩",
        "巴波萨烧烤",
        "老藤树食栈",
        "星露台餐厅",
        "皮诺丘乡村厨房"
    ]

    static let shops: [String] = [
        "米奇大街·M大街购物廊",
        "奇想花园·甜心糖果屋",
        "宝藏湾·海盗集市"
    ]

    static let hotels: [String] = [
        "上海迪士尼乐园酒店",
        "玩具总动员酒店"
    ]

    static let transports: [String] = [
        "地铁11号线",
        "出租车/网约车",
        "停车场",
        "班车"
    ]

    /// Preset location names for a location type. "项目" returns all
    /// attraction names; "其他" has no presets (custom text only).
    static func names(for locationType: String) -> [String] {
        switch locationType {
        case "餐厅": return restaurants
        case "商店": return shops
        case "项目": return AttractionData.all.map(\.name)
        case "酒店": return hotels
        case "交通": return transports
        default: return []
        }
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
