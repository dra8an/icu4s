"""The inputs of the comparison of charset detection with ICU4C (Scripts/verify-icu4c.sh charsetdetection): sentences in
many languages, each encoded (Python's codecs) in every charset that can hold it, in several lengths, some wrapped in
HTML markup, with and without byte order marks; and random bytes from a fixed seed. One input on each line, as
hexadecimal bytes.

    python3 -I -B Verification/charset_inputs.py > work/verify/charset-inputs.txt
"""
import os
import random

TEXTS = {
    "en": "The quick brown fox jumps over the lazy dog. This is a test of the detection of the charset of a text, and of its language.",
    "de": "Der schnelle braune Fuchs springt über den faulen Hund. Die Größe der Straße ist für die Bürger nicht so wichtig, aber schön.",
    "fr": "Le rapide renard brun saute par-dessus le chien paresseux. C'est une très belle journée à Paris, où les cafés sont ouverts.",
    "es": "El rápido zorro marrón salta sobre el perro perezoso. La niña está en la escuela con su señora y el niño en el jardín.",
    "it": "La volpe veloce salta sopra il cane pigro. Questa è una prova della rilevazione del set di caratteri di un testo italiano.",
    "pt": "A rápida raposa marrom pula sobre o cão preguiçoso. São Paulo é uma cidade muito grande, com milhões de habitantes.",
    "nl": "De snelle bruine vos springt over de luie hond. Dit is een test van de herkenning van de tekenset van een Nederlandse tekst.",
    "sv": "Den snabba bruna räven hoppar över den lata hunden. Det här är ett test av igenkänning av teckenkodningen för en svensk text.",
    "da": "Den hurtige brune ræv springer over den dovne hund. Dette er en test af genkendelse af tegnsættet for en dansk tekst på nettet.",
    "no": "Den raske brune reven hopper over den late hunden. Dette er en test av gjenkjenning av tegnsettet for en norsk tekst på nettet.",
    "cs": "Příliš žluťoučký kůň úpěl ďábelské ódy. Toto je zkouška rozpoznání znakové sady českého textu, který obsahuje háčky a čárky.",
    "pl": "Zażółć gęślą jaźń. Pchnąć w tę łódź jeża lub ośm skrzyń fig. To jest test rozpoznawania zestawu znaków polskiego tekstu.",
    "hu": "Árvíztűrő tükörfúrógép. Ez egy próba a magyar szöveg karakterkészletének felismerésére, amely ékezetes betűket tartalmaz.",
    "ro": "Această frază este un test pentru detectarea setului de caractere al unui text românesc, care conține diacritice și altele.",
    "ru": "Съешь же ещё этих мягких французских булок да выпей чаю. Это проверка определения кодировки русского текста в интернете.",
    "el": "Γαζέες καὶ μυρτιὲς δὲν θὰ βρῶ πιὰ στὸ χρυσαφὶ ξέφωτο. Αυτή είναι μια δοκιμή της αναγνώρισης του συνόλου χαρακτήρων.",
    "tr": "Pijamalı hasta yağız şoföre çabucak güvendi. Bu, Türkçe bir metnin karakter kümesinin tanınmasının bir sınamasıdır.",
    "he": "דג סקרן שט בים מאוכזב ולפתע מצא חברה. זהו מבחן של זיהוי קבוצת התווים של טקסט בעברית, שנכתב לצורך הבדיקה.",
    "ar": "نص حكيم له سر قاطع وذو شأن عظيم مكتوب على ثوب أخضر ومغلف بجلد أزرق. هذا اختبار لاكتشاف مجموعة الحروف في نص عربي.",
    "ja": "いろはにほへと ちりぬるを わかよたれそ つねならむ。これは日本語の文章の文字コードを判定するための試験です。東京は大きな都市です。",
    "zh": "我能吞下玻璃而不伤身体。这是一个用于检测中文文本字符集的测试，其中包含常用汉字和标点符号。北京是中国的首都。",
    "zh-Hant": "我能吞下玻璃而不傷身體。這是一個用於檢測中文文本字元集的測試，其中包含常用漢字和標點符號。台北是一個城市。",
    "ko": "다람쥐 헌 쳇바퀴에 타고파. 이것은 한국어 문장의 문자 집합을 판별하기 위한 시험입니다. 서울은 아주 큰 도시입니다.",
    "uk": "Чуєш їх, доцю, га? Кумедна ж ти, прощайся без ґольфів! Це перевірка визначення кодування українського тексту.",
    "th": "เป็นมนุษย์สุดประเสริฐเลิศคุณค่า นี่คือการทดสอบการตรวจหาชุดอักขระของข้อความภาษาไทย",
}
ENCODINGS = ["utf-8", "utf-8-sig", "utf-16-be", "utf-16-le", "utf-16", "utf-32-be", "utf-32-le", "utf-32",
             "iso-8859-1", "iso-8859-2", "iso-8859-5", "iso-8859-6", "iso-8859-7", "iso-8859-8", "iso-8859-9",
             "windows-1250", "windows-1251", "windows-1252", "windows-1253", "windows-1254", "windows-1255", "windows-1256",
             "koi8-r", "shift_jis", "euc-jp", "euc-kr", "gb18030", "big5", "iso-2022-jp", "iso-2022-kr", "cp424", "cp037"]


def main():
    rng = random.Random(int(os.environ.get("MONKEY_SEED", 0)) * 1000003 + 20261121)
    out = []
    for language, text in TEXTS.items():
        for encoding in ENCODINGS:
            try:
                full = text.encode(encoding)
            except UnicodeEncodeError:
                continue
            for length in (len(text), len(text) // 2, 12, 4):
                piece = text[:length]
                try:
                    data = piece.encode(encoding)
                except UnicodeEncodeError:
                    continue
                out.append(data)
            wrapped = ("<html><head><title>t</title></head><body><p class=\"x\">" + text + "</p><p>" + text + "</p><br/><hr/></body></html>")
            try:
                out.append(wrapped.encode(encoding))
            except UnicodeEncodeError:
                pass
            if full:
                out.append(full * 3)
    for _ in range(200):
        out.append(bytes(rng.randrange(256) for _ in range(rng.randint(1, 120))))
    out.append(b"")
    for data in out:
        print(" ".join("%02X" % b for b in data))


main()
