"""The kind converters: the tables of the converters with a mapping table, from ICU4C's mapping files
(data/mappings/*.ucm, put into work/icu-mappings by Scripts/get-icu-mappings.sh).

A key is the number of 28 bits of the name of the converter: ICU4C's name, which is the name of its mapping file
("ibm-1252_P100-2000", "windows-936-2000"). tables.name_number28.
A value is the bytes of the converter as ICU4C's .cnv file has them after its data header: the static data, the
MBCS tables and the extension tables (DataBuild/makeconv.py). The values of this kind have a length of 32 bits.
Only root ("und") has entries: a converter does not depend on a locale.
"""
import glob
import os

import makeconv
import tables


class Converters:
    kind = "converters"

    def __init__(self, folder):
        self.folder = folder
        self.names = []

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        entries, numbers = {}, {}
        for path in sorted(glob.glob(os.path.join(self.folder, "*.ucm"))):
            name = os.path.basename(path)[:-4]
            number = tables.name_number28(name)
            if number in numbers:
                raise ValueError("2 converters with one number: %s and %s" % (numbers[number], name))
            numbers[number] = name
            data, _, _ = makeconv.create_converter(path)
            entries[number] = data
            self.names.append(name)
        table.entries["und"] = entries
        print("converters: %d converters, %d bytes" % (len(entries), sum(len(data) for data in entries.values())))
        return table
