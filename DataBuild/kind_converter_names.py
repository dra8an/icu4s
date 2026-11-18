"""The kind converters/names: the names of the converters, from ICU4C's list of names (data/mappings/convrtrs.txt,
put into work/icu-mappings by Scripts/get-icu-mappings.sh).

One value, under root ("und") and the key 0: ICU4C's alias table, the bytes of cnvalias.icu after its data header
(DataBuild/gencnval.py). It has every name of every converter of ICU4C (also those with no mapping table, as
"UTF-8"), the names of each converter in each standard (IANA, MIME, WINDOWS, ...), and which converter a name opens.
The library reads it as ICU4C's ucnv_io.cpp does. Its length has 32 bits, as the values of converters.
"""
import os

import gencnval
import tables


class ConverterNames:
    kind = "converters/names"

    def __init__(self, folder):
        self.folder = folder

    def read(self, locale, root):
        pass

    def finish(self, locales):
        table = tables.Table(self.kind)
        data = gencnval.create_alias_table(os.path.join(self.folder, "convrtrs.txt"))
        table.entries["und"] = {0: data}
        print("converters/names: %d bytes" % len(data))
        return table
