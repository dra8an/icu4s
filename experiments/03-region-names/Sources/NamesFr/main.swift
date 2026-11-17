// An app whose code names .fr.

import ICU4S

print("fr:", ICUDisplayNames.regions.names(in: .fr)["DE"] ?? "(DE)")
