"""What every kind needs from CLDR: the locales, their parents, and which values to skip."""
import os
import xml.etree.ElementTree as ElementTree

SKIPPED_DRAFTS = {"unconfirmed", "provisional"}   # as the data build of ICU does
INHERIT = "↑↑↑"                     # the CLDR marker for "use the value that is inherited"


def locale_of_file(stem):
    return "und" if stem == "root" else stem.replace("_", "-")


def file_of_locale(locale):
    return "root" if locale == "und" else locale.replace("-", "_")


def usable(element, skipped):
    """True for a value that the data takes. It counts each reason to skip a value."""
    if element.get("alt"):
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
    for locale in sorted(locales):
        path = os.path.join(main, file_of_locale(locale) + ".xml")
        if not os.path.exists(path):
            raise SystemExit("CLDR has no file for the locale %s" % locale)
        yield locale, ElementTree.parse(path).getroot()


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
