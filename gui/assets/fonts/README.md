# Bundled fonts — grimoire theme

| Family | Files | Licence | Upstream |
|---|---|---|---|
| Cormorant Garamond (titles) | `CormorantGaramond-{Medium,MediumItalic,SemiBold,Bold}.ttf` | SIL OFL 1.1 — `OFL-CormorantGaramond.txt` | github.com/google/fonts `ofl/cormorantgaramond` |
| Inter (body) | `Inter-{Regular,Medium,SemiBold,Bold}.ttf` | SIL OFL 1.1 — `OFL-Inter.txt` | github.com/google/fonts `ofl/inter` |

**Why bundled**: the app runs offline on the GM's machine; the old theme fetched Inter
at runtime through `google_fonts`, so a first launch without network silently fell back
to the system font.

**How they were produced** (reproducible): the upstream files are variable fonts. Flutter
on Windows renders a variable font at its default instance unless every `TextStyle`
carries `fontVariations`, so we ship **static instances** instead, cut with fontTools:

```python
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools import subset
# e.g. Cormorant Garamond SemiBold
st = instancer.instantiateVariableFont(TTFont("CormorantGaramond[wght].ttf"), {"wght": 600})
st.save("CormorantGaramond-SemiBold.ttf")
# then Latin subset (French game content; other scripts fall back to system fonts):
# U+0000-02FF, U+0300-036F, U+1E00-1EFF, U+2000-206F, U+20A0-20CF, U+2100-22FF,
# U+2500-25FF, U+FB00-FB06 — layout features and names kept, hinting dropped.
```

Inter instances use `opsz=14` (text optical size).
