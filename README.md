# ReksAI

Rasm, video, ovoz va xabarlarda sun'iy intellekt bilan yaratilgan kontent belgilarini aniqlaydigan, o'zbek tilidagi ilova.
Natija ehtimoliy, yakuniy hukm emas.

| Papka | Tarkibi |
|---|---|
| `server/` | Python, FastAPI tahlil serveri ([qo'llanma](server/README.md)) |
| `app/` | Flutter ilova (veb, Android, iOS) |

## Ishga tushirish (Windows)
Kerak: Python 3.12+, FFmpeg, Flutter.

    cd server
    python -m venv .venv
    .venv\Scripts\python -m pip install -r requirements.txt
    cd ..\app
    flutter pub get
    flutter build web --release
    cd ..
    .\ishga_tushirish.bat

Loyiha yo'lida apostrof bo'lsa, ilovani `veb_yigish.ps1` bilan yig'ing.
