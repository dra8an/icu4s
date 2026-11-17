import ICUDynamicC
import ICUValueC

let name = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "hebrew"
if let calendar = icuCalendar(named: name) {
    print("AppCDynamic:", ICUDateFormatter(calendar: calendar, locale: .en).describe())
} else {
    print("AppCDynamic: no calendar named", name)
}
