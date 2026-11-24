// IDNA and spoof checks: the app of ../Sources/Demo10Domains, against the shared library (Demos/build.py).
import Demo10DomainsKit

let idna = DomainNameConverter()
print(idna.toASCII("bücher.example").text, idna.toUnicode("xn--mnchen-3ya.de").text)
let spoof = SpoofChecker()
print(!spoof.areConfusable("paypal", "\u{440}\u{430}\u{443}\u{440}\u{430}l").isEmpty, spoof.skeleton("ℌello"))
print(spoof.check("Ελληνικάlatin").checks.isEmpty ? "passes" : "fails the checks")
