"""Measures what the default sets of keys would cost for an app (decision 112): when the code takes a currency, a unit or
a zone at run time, the data tool chooses them from the app's locales instead of stopping.

    python3 -I -B Verification/measure_defaults.py <locale> ...

It writes the configuration of work/MeasureApp (an app that takes the locale, the currency, the unit and the zone at run
time) for each candidate rule, runs the data tool, and prints the bytes of each kind. The candidates:

  regions     the region of each locale (its own, or by CLDR's likely subtags: "de" is DE, "ar" is EG)
  currencies  the currencies in use in those regions (CLDR's currencyData, tender, no end date)
  zones       the zones of those regions (zoneinfo64's region of each zone; the identifiers of CLDR)
  units       the units of CLDR's unit preferences for those regions and for the world (001), for every usage
"""
import os
import re
import subprocess
import sys
import json
from xml.etree import ElementTree

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(HERE, "DataBuild"))
import cldr  # noqa: E402
import kind_zone_rules  # noqa: E402

CLDR = os.path.join(HERE, "work", "cldr", "common")
locales = sys.argv[1:]
regions = cldr.regions_of(CLDR, locales)
region_set = {regions[name] for name in locales}

supplemental = ElementTree.parse(os.path.join(CLDR, "supplemental", "supplementalData.xml")).getroot()
currencies = set()
for region in supplemental.findall("./currencyData/region"):
    if region.get("iso3166") in region_set:
        for currency in region.findall("currency"):
            if currency.get("to") is None and currency.get("tender") != "false":
                currencies.add(currency.get("iso4217"))

rules = kind_zone_rules.ZoneRules() if hasattr(kind_zone_rules, "ZoneRules") else None
names, _, _, _, zone_regions = kind_zone_rules.parse(os.path.join(HERE, "DataBuild", "input", "zoneinfo64.txt"))
zones = sorted(name for name in names if zone_regions.get(name) in region_set and "/" in name and not name.startswith("SystemV"))

units_root = ElementTree.parse(os.path.join(CLDR, "supplemental", "units.xml")).getroot()
units, default_units = set(), set()
for group in units_root.findall(".//unitPreferences"):
    for preference in group.findall("unitPreference"):
        if set(preference.get("regions", "").split()) & (region_set | {"001"}):
            for part in preference.text.split("-and-"):
                units.add(part.strip())
                if group.get("usage") == "default":
                    default_units.add(part.strip())

print("locales:", " ".join(locales))
print("regions:", " ".join(sorted(region_set)))
print("currencies (%d):" % len(currencies), " ".join(sorted(currencies)))
print("zones (%d)" % len(zones))
print("units (%d), of the default usage (%d):" % (len(units), len(default_units)), " ".join(sorted(default_units)))

TOOL = os.path.join(HERE, ".build", "debug", "icu4s-data")
APP = os.path.join(HERE, "work", "MeasureApp")


def measure(label, keys):
    with open(os.path.join(APP, "icu-data.json"), "w") as f:
        json.dump({"locales": locales, "keys": keys}, f)
    out = subprocess.run([TOOL, "update", "--package", APP, "--data-target", "DemoAppICUData"], capture_output=True, text=True).stdout
    sizes = dict(re.findall(r"^data: ([a-z/]+) +([\d,]+) bytes", out, re.M))
    total = re.search(r"^data: in total +([\d,]+)", out, re.M)
    print("%-28s currencies %9s  units %9s  zones/names %9s  zones/rules %9s  total %9s" % (
        label, sizes.get("currencies"), sizes.get("units"), sizes.get("zones/names"), sizes.get("zones/rules"), total.group(1) if total else "?"))


measure("one of each", {"currency": ["EUR"], "unit": ["meter"], "zone": ["Europe/Berlin"]})
measure("from the regions", {"currency": sorted(currencies), "unit": sorted(units), "zone": zones})
measure("regions, default usage", {"currency": sorted(currencies), "unit": sorted(default_units), "zone": zones})
measure("regions, all zone rules", {"currency": sorted(currencies), "unit": sorted(units), "zone": zones + ["*"]} if False else
        {"currency": sorted(currencies), "unit": sorted(units), "zone": ["*"]})
measure("all", {"currency": ["*"], "unit": ["*"], "zone": ["*"]})
