"""What every kind needs from CLDR: the locales, their parents, and which values to skip."""
import os
import re
import xml.etree.ElementTree as ElementTree

SKIPPED_DRAFTS = {"unconfirmed", "provisional"}   # as the data build of ICU does
INHERIT = "↑↑↑"                     # the CLDR marker for "use the value that is inherited"
NO_VALUE = "∅∅∅"                    # the CLDR marker for "no value here, and none from the parent"


def canonical(identifier):
    """The one form of a locale identifier in the data, the manifest and the library (BCP 47):
    "de_at" gives "de-AT", "zh_hant_HK" gives "zh-Hant-HK", "ca_ES_VALENCIA" gives "ca-ES-valencia"."""
    parts = re.split(r"[-_]", identifier)
    result = [parts[0].lower()]
    for part in parts[1:]:
        if len(part) == 4 and part.isalpha():
            result.append(part.title())
        elif len(part) == 2 or (len(part) == 3 and part.isdigit()):
            result.append(part.upper())
        else:
            result.append(part.lower())
    return "-".join(result)


def locale_of_file(stem):
    return "und" if stem == "root" else canonical(stem)


def usable(element, skipped, alt_is_part_of_the_name=False):
    """True for a value that the data takes. It counts each reason to skip a value.
    alt_is_part_of_the_name: the caller takes the forms of a value ("alt") as values of their own."""
    if element.get("alt") and not alt_is_part_of_the_name:
        skipped["alt"] += 1
    elif element.get("draft") in SKIPPED_DRAFTS:
        skipped["draft"] += 1
    elif element.text == INHERIT:
        skipped["inherit"] += 1
    else:
        return True
    return False


def parents_of(cldr, locales):
    """The parent of each locale: the explicit parents of CLDR, then the identifier without its last part."""
    explicit = {}
    supplemental = ElementTree.parse(os.path.join(cldr, "supplemental", "supplementalData.xml")).getroot()
    for group in supplemental.findall("parentLocales"):
        if group.get("component"):
            continue   # parents that are only for collation, plurals and so on
        for element in group.findall("parentLocale"):
            for child in element.get("locales").split():
                explicit[locale_of_file(child)] = locale_of_file(element.get("parent"))

    def parent_of(locale):
        if locale == "und":
            return None
        if locale in explicit:
            return explicit[locale]
        while "-" in locale:
            locale = locale.rsplit("-", 1)[0]
            if locale in locales:
                return locale
        return "und"

    result = {locale: parent_of(locale) for locale in locales}
    for locale, parent in result.items():
        if parent is not None and parent not in result:
            raise SystemExit("the parent %s of %s is not in the list of locales" % (parent, locale))
    return result


def main_files(cldr, locales):
    """Each locale of the list with the root element of its file in common/main."""
    main = os.path.join(cldr, "main")
    files = {locale_of_file(name[:-4]): name for name in os.listdir(main) if name.endswith(".xml")}
    for locale in sorted(locales):
        if locale not in files:
            raise SystemExit("CLDR has no file for the locale %s" % locale)
        yield locale, ElementTree.parse(os.path.join(main, files[locale])).getroot()


def without_inherited(own, parents, same_as_parent=None):
    """For each locale, only the entries that differ from what its parents give for the same key.

    A value that a parent gets through a fallback of root does not count: the fallback starts
    again at the first locale, so it can give another value there.
    """
    resolved, result = {}, {}

    def resolve(locale):
        if locale not in resolved:
            parent = parents[locale]
            base = dict(resolve(parent)) if parent else {}
            kept = {key: value for key, value in own.get(locale, {}).items() if base.get(key) != value}
            if kept:
                result[locale] = kept
            base.update(own.get(locale, {}))
            resolved[locale] = base
        return resolved[locale]

    for locale in parents:
        resolve(locale)
    return result


def regions_of(cldr, locales, root_region="001"):
    """The region of each locale, for the data of CLDR that is by region (the week rules): the region
    of the identifier, or else the region that the likely subtags of CLDR give for its language and script.
    `root_region`: the region of root. None: the region that the likely subtags give for "und"."""
    likely = {}
    root = ElementTree.parse(os.path.join(cldr, "supplemental", "likelySubtags.xml")).getroot()
    for element in root.findall("./likelySubtags/likelySubtag"):
        likely[canonical(element.get("from"))] = canonical(element.get("to"))

    def region_of(locale):
        parts = locale.split("-")
        language = parts[0]
        script = next((part for part in parts[1:] if len(part) == 4 and part.isalpha()), None)
        region = next((part for part in parts[1:] if (len(part) == 2 and part.isalpha()) or (len(part) == 3 and part.isdigit())), None)
        if region:
            return region
        if locale == "und" and root_region:
            return root_region   # root has the rules of the world, as in ICU4C
        for key in ([language + "-" + script] if script else []) + [language] + (["und-" + script] if script else []) + ["und"]:
            if key in likely:
                return next(part for part in likely[key].split("-")[1:] if len(part) == 2 or part.isdigit())
        return "001"

    return {locale: region_of(locale) for locale in locales}


def set_fallbacks(calendars, sets, code_of_calendar, default_types=None):
    """The aliases of root for the sets of a kind with calendars: calendar * 256 + set -> calendar * 256 + set.

    calendars: the calendar elements of root. sets: (set id, path below a calendar), where a path
    is a list of (element, type). An alias can be at any element of a path. Its target is that
    place with the alias path applied, and then the rest of the path.
    default_types: for an element, the type that it has when the attribute is missing.
    """
    default_types = default_types or {}
    by_name = {calendar.get("type"): calendar for calendar in calendars}
    set_of_path = {tuple(path): a_set for a_set, path in sets}
    fallbacks = {}

    def type_of(element):
        return element.get("type") or default_types.get(element.tag)

    for name, calendar in by_name.items():
        for a_set, path in sets:
            full = [("calendar", name)] + path
            element, alias, depth = calendar, None, 1
            while True:
                found = element.find("alias")
                if found is not None:
                    alias = found
                    break
                if depth == len(full):
                    break
                step, value = full[depth]
                element = next((child for child in element if child.tag == step and type_of(child) == value), None)
                if element is None:
                    break
                depth += 1
            if alias is None:
                continue
            if alias.get("source") != "locale":
                raise SystemExit("an alias with another source: %s" % alias.get("source"))
            target = full[:depth]            # the element that holds the alias
            for token in alias.get("path").split("/"):
                if token == "..":
                    target.pop()
                else:
                    match = re.fullmatch(r"(\w+)(?:\[@type='([^']+)'\])?", token)
                    target.append((match.group(1), match.group(2) or default_types.get(match.group(1))))
            target += full[depth:]
            if target[0][0] != "calendar" or target[0][1] not in by_name or tuple(target[1:]) not in set_of_path:
                raise SystemExit("an alias of %s that leaves the sets of the kind: %s" % (name, alias.get("path")))
            fallbacks[code_of_calendar[name] << 8 | a_set] = code_of_calendar[target[0][1]] << 8 | set_of_path[tuple(target[1:])]
    return fallbacks
