import json
from html import escape
from pathlib import Path
from urllib.parse import quote

root = Path(__file__).resolve().parents[1]
content = json.loads((root / "YoursTruly/Help.json").read_text())
site = root / "docs"
site.mkdir(exist_ok=True)
email = escape(content["email"])

for name, filename in [("support", "index.html"), ("privacy", "privacy.html")]:
    page = content[name]
    title = escape(page["title"])
    block = '<details><summary>{}</summary><p>{}</p></details>' if name == "support" else '<section><h2>{}</h2><p>{}</p></section>'
    sections = "\n".join(
        block.format(escape(item["title"]), escape(item["text"]))
        for item in page["sections"]
    )
    tip = "<p>For troubleshooting, include your iPhone model and iOS version. Leave out private quotes.</p>" if name == "support" else ""
    subject = quote("Yours Truly " + page["title"])
    (site / filename).write_text(f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<title>{title} · Yours Truly</title>
<link rel="stylesheet" href="style.css">
<link rel="icon" href="icon.png">
</head>
<body>
<header>
<a href="index.html" class="brand"><img src="icon.png" width="44" height="44" alt="">Yours Truly</a>
<nav aria-label="Help"><a href="index.html">Support</a><a href="privacy.html">Privacy</a></nav>
</header>
<main>
<h1>{title}</h1>
<p>{escape(page["intro"])}</p>
{sections}
<section>
<h2>Contact me</h2>
{tip}
<a class="email" href="mailto:{email}?subject={subject}">{email}</a>
</section>
</main>
<footer>Yours Truly for iPhone</footer>
</body>
</html>
""")
