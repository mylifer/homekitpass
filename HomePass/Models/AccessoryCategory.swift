import Foundation

/// HomeKit Accessory Protocol kategori kimlikleri (QR kodun içinde kodlanır).
enum AccessoryCategory: Int, CaseIterable, Identifiable, Codable {
    case unknown = 0
    case other = 1
    case bridge = 2
    case fan = 3
    case garageDoorOpener = 4
    case lightbulb = 5
    case doorLock = 6
    case outlet = 7
    case `switch` = 8
    case thermostat = 9
    case sensor = 10
    case securitySystem = 11
    case door = 12
    case window = 13
    case windowCovering = 14
    case programmableSwitch = 15
    case rangeExtender = 16
    case ipCamera = 17
    case videoDoorbell = 18
    case airPurifier = 19
    case heater = 20
    case airConditioner = 21
    case humidifier = 22
    case dehumidifier = 23
    case appleTV = 24
    case homePod = 25
    case speaker = 26
    case airPort = 27
    case sprinkler = 28
    case faucet = 29
    case showerHead = 30
    case television = 31
    case remote = 32
    case router = 33
    case audioReceiver = 34
    case setTopBox = 35
    case streamingStick = 36

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .unknown: "Belirtilmemiş"
        case .other: "Diğer"
        case .bridge: "Köprü"
        case .fan: "Vantilatör"
        case .garageDoorOpener: "Garaj kapısı"
        case .lightbulb: "Ampul"
        case .doorLock: "Kapı kilidi"
        case .outlet: "Priz"
        case .switch: "Anahtar"
        case .thermostat: "Termostat"
        case .sensor: "Sensör"
        case .securitySystem: "Güvenlik sistemi"
        case .door: "Kapı"
        case .window: "Pencere"
        case .windowCovering: "Perde / jaluzi"
        case .programmableSwitch: "Programlanabilir düğme"
        case .rangeExtender: "Menzil genişletici"
        case .ipCamera: "Kamera"
        case .videoDoorbell: "Görüntülü kapı zili"
        case .airPurifier: "Hava temizleyici"
        case .heater: "Isıtıcı"
        case .airConditioner: "Klima"
        case .humidifier: "Nemlendirici"
        case .dehumidifier: "Nem alıcı"
        case .appleTV: "Apple TV"
        case .homePod: "HomePod"
        case .speaker: "Hoparlör"
        case .airPort: "AirPort"
        case .sprinkler: "Sulama"
        case .faucet: "Musluk"
        case .showerHead: "Duş başlığı"
        case .television: "Televizyon"
        case .remote: "Kumanda"
        case .router: "Router"
        case .audioReceiver: "Ses alıcısı"
        case .setTopBox: "TV kutusu"
        case .streamingStick: "Yayın çubuğu"
        }
    }

    var symbolName: String {
        switch self {
        case .unknown: "house"
        case .other: "questionmark.square.dashed"
        case .bridge: "point.3.connected.trianglepath.dotted"
        case .fan: "fan"
        case .garageDoorOpener: "door.garage.closed"
        case .lightbulb: "lightbulb"
        case .doorLock: "lock"
        case .outlet: "powerplug"
        case .switch: "lightswitch.on"
        case .thermostat: "thermometer.medium"
        case .sensor: "sensor"
        case .securitySystem: "shield.lefthalf.filled"
        case .door: "door.left.hand.closed"
        case .window: "window.vertical.closed"
        case .windowCovering: "blinds.vertical.closed"
        case .programmableSwitch: "button.programmable"
        case .rangeExtender: "dot.radiowaves.left.and.right"
        case .ipCamera: "video"
        case .videoDoorbell: "video.doorbell"
        case .airPurifier: "air.purifier"
        case .heater: "heater.vertical"
        case .airConditioner: "air.conditioner.horizontal"
        case .humidifier: "humidifier"
        case .dehumidifier: "dehumidifier"
        case .appleTV: "appletv"
        case .homePod: "homepod"
        case .speaker: "hifispeaker"
        case .airPort: "wifi"
        case .sprinkler: "sprinkler.and.droplets"
        case .faucet: "spigot"
        case .showerHead: "shower"
        case .television: "tv"
        case .remote: "av.remote"
        case .router: "wifi.router"
        case .audioReceiver: "hifireceiver"
        case .setTopBox: "tv.and.mediabox"
        case .streamingStick: "mediastick"
        }
    }

    /// Seçim listelerinde gösterilecek sıralı kategoriler.
    static var sortedForPicker: [AccessoryCategory] {
        [.unknown] + allCases.filter { $0 != .unknown }.sorted {
            $0.displayName.localizedCompare($1.displayName) == .orderedAscending
        }
    }
}
