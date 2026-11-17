import ICUDynamicSwift
import ICUValueSwift

let name = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "hebrew"
if let calendar = calendarSystem(named: name) {
    print("AppSwiftDynamic:", DateFormatter(calendar: calendar, locale: .en).describe())
} else {
    print("AppSwiftDynamic: no calendar named", name)
}
