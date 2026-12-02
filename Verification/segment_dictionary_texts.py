"""Texts of the scripts with dictionaries (Thai, Lao, Burmese, Khmer; Chinese and Japanese since T6 step 2) for the comparison of segmentation with ICU4C
(overnight T6, decision 204): the inputs of ICU4C's test files Thai_graphclust_model4_heavy_Test.txt and
Burmese_graphclust_model5_heavy_Test.txt (their outputs are of ICU4C's LSTM models, not used), the texts of rbbitst.txt
in these scripts (the marks of breaks taken out), and names of CLDR's lo, km, my and th files run together without
spaces (3 to a text); for Chinese and Japanese, the rbbitst.txt texts in Han or kana and names of CLDR's ja, zh, zh_Hant
and yue files (languages and territories, 3 to a text).

    python3 -I -B segment_dictionary_texts.py <icu4c/source/test/testdata> <CLDR common/main> > segment-dictionary-texts.txt
"""
import os
import re
import sys
import xml.etree.ElementTree as ElementTree

testdata, main = sys.argv[1], sys.argv[2]
SCRIPTS = re.compile(r"[฀-໿က-႟ក-៿ꧠ-꧿ꩠ-ꩿ]")
CJ = re.compile(r"[\u3040-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uff66-\uff9f]")
texts = []
for name in ["Thai_graphclust_model4_heavy_Test.txt", "Burmese_graphclust_model5_heavy_Test.txt"]:
    for line in open(os.path.join(testdata, name), encoding="utf-8"):
        if line.startswith("Input:"):
            texts.append(line.split("\t", 1)[1].strip())
data = open(os.path.join(testdata, "rbbitst.txt"), encoding="utf-8").read()
for block in re.findall(r"<data>(.*?)</data>", data, re.S):
    text = re.sub(r"<\d+>|•|\\\n|\n", "", block)
    text = re.sub(r"\\u([0-9a-fA-F]{4})", lambda m: chr(int(m.group(1), 16)), text)
    if (SCRIPTS.search(text) or CJ.search(text)) and "\\" not in text:
        texts.append(text.strip())
for locale in ["th", "lo", "km", "my"]:
    root = ElementTree.parse(os.path.join(main, locale + ".xml")).getroot()
    names = [element.text for element in root.findall("./localeDisplayNames/languages/language")
             if element.text and not element.get("alt") and SCRIPTS.search(element.text) and " " not in element.text]
    for k in range(0, min(len(names), 150), 3):
        texts.append("".join(names[k:k + 3]))
for locale in ["ja", "zh", "zh_Hant", "yue"]:
    root = ElementTree.parse(os.path.join(main, locale + ".xml")).getroot()
    for path in ["./localeDisplayNames/languages/language", "./localeDisplayNames/territories/territory"]:
        names = [element.text for element in root.findall(path)
                 if element.text and not element.get("alt") and CJ.search(element.text) and " " not in element.text]
        for k in range(0, min(len(names), 150), 3):
            texts.append("".join(names[k:k + 3]))
seen = set()
for text in texts:
    if text and text not in seen and "\t" not in text and not re.search("[\ud800-\udfff]", text):
        seen.add(text)
        print(text)
