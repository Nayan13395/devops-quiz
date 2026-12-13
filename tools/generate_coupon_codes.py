import csv
import hashlib
import pathlib
import re
import secrets


root = pathlib.Path(r"C:\devops_quiz")
theme_text = (root / "lib/models/app_theme.dart").read_text(encoding="utf-8")
blocks = re.findall(r"AppThemeInfo\((.*?)\),", theme_text, re.S)
special_themes = []
for block in blocks:
    if "category: ThemeCategory.special" not in block:
        continue
    enum_match = re.search(r"type:\s*AppThemeType\.([A-Za-z0-9]+)", block)
    name_match = re.search(r"name:\s*'([^']+)'", block)
    if enum_match and name_match:
        special_themes.append((enum_match.group(1), name_match.group(1)))


def normalized(code):
    return code.strip().upper()


def salted(code):
    salt = secrets.token_hex(16)
    digest = hashlib.sha256((salt + normalized(code)).encode("utf-8")).hexdigest()
    return digest, salt


def generate(prefix):
    alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    suffix = "".join(secrets.choice(alphabet) for _ in range(10))
    return f"DQ-{prefix}-{suffix}"


rows = []
scopes = [
    ("T", "all_themes", "All themes"),
    ("G", "all_games", "All game levels"),
    ("Q", "all_quizzes", "All quizzes/categories"),
    ("C", "certificates", "Certificates"),
    ("A", "achievements", "Achievements"),
    ("TE", "timer_extended", "Extended Quiz Timer (45s & 60s)"),
    ("TO", "timer_off", "Quiz Timer Off"),
    ("IRON", "ironman_champion", "Ironman Champion (All Themes)"),
]
for prefix, entitlement, unlocks in scopes:
    code = generate(prefix)
    digest, salt = salted(code)
    rows.append((code, entitlement, unlocks, digest, salt))
for enum_name, theme_name in special_themes:
    code = generate("S" + re.sub(r"[^A-Z]", "", enum_name.upper())[:8])
    entitlement = f"theme:{enum_name}"
    unlocks = f"Special theme: {theme_name}"
    digest, salt = salted(code)
    rows.append((code, entitlement, unlocks, digest, salt))

csv_path = root / "translator/cache/coupon_codes/generated_coupon_codes.csv"
csv_path.parent.mkdir(parents=True, exist_ok=True)
with csv_path.open("w", encoding="utf-8", newline="") as handle:
    writer = csv.writer(handle)
    writer.writerow(["code", "entitlement", "unlocks", "sha256", "salt"])
    for code, entitlement, unlocks, digest, salt in rows:
        writer.writerow([code, entitlement, unlocks, digest, salt])

for code, entitlement, unlocks, digest, salt in rows:
    print(f"{entitlement}|{digest}|{salt}")
