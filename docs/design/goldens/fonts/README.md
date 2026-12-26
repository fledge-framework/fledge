# Golden-test fonts

These are the exact files `google_fonts` 9.0.0 downloads at runtime for the docs site, so the golden picture uses the same letters as the live site. They are used only by `../theme_test.dart`; nothing declares them as app assets.

Each was fetched from `https://fonts.gstatic.com/s/a/<sha256>.ttf` and checked against the hash and length listed in `google_fonts`' source (`lib/src/google_fonts_parts/part_i.dart` and `part_f.dart`).

| File | google_fonts family | sha256 | Bytes |
| --- | --- | --- | --- |
| `Inter-Regular.ttf` | `Inter_regular` | `15b294b67f2f8bbc04d990023ef4aec66502b87dc9040d84abe5f896ccb693de` | 324796 |
| `Inter-Medium.ttf` | `Inter_500` | `36a36ff7ac46dc2aeceac3a80a87a67e7b844b8fc936699259aac8fba9bcf734` | 325280 |
| `Inter-SemiBold.ttf` | `Inter_600` | `334bb2c51aeba5f566abac8d03a7e75ab3234d6926b52e92a85dc704129258b5` | 326024 |
| `Inter-Bold.ttf` | `Inter_700` | `76121a34a606cc8a0e1ef5a47d2b9ba9678c41f5c852d63eb28f62069373bfad` | 326444 |
| `FiraCode-Regular.ttf` | `FiraCode_regular` | `84942fb6a90299c35212733db8e759512fede8b1f4adbcdbb69914f550994fbb` | 178724 |

Licences (SIL Open Font License 1.1), from the `google/fonts` repository:
- Inter: `OFL-Inter.txt` (`ofl/inter/OFL.txt`)
- Fira Code: `OFL-FiraCode.txt` (`ofl/firacode/OFL.txt`)

If `google_fonts` is upgraded and its hashes change, replace the files from the new hashes and regenerate the golden.
