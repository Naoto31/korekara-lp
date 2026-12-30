"""ページで使う文字だけのフォントを作る。
準備: npm i --no-save @expo-google-fonts/shippori-mincho @expo-google-fonts/zen-kaku-gothic-new && pip install fonttools brotli
"""
import glob, pathlib, subprocess, sys
root = pathlib.Path(__file__).resolve().parent.parent
text = "".join(p.read_text() for p in [root/"index.html", root/"demo/index.html", root/"region/index.html", root/"town/index.html", root/"data.js", root/"app/index.html", root/"app/admin.html", root/"app/kuraberu.html", root/"about/index.html"])
# 見本では利用者が自由に入力するため、かなと英数字は全部入れる
text += "".join(map(chr, [*range(0x20, 0x7f), *range(0x3041, 0x30ff)]))
(root/"tools/.chars").write_text("".join(sorted(set(text))))
for out, pat in {"mincho-600": "*ShipporiMincho_700Bold.ttf", "kaku-500": "*ZenKakuGothicNew_500Medium.ttf", "kaku-700": "*ZenKakuGothicNew_700Bold.ttf"}.items():
    src = glob.glob(str(root/"node_modules/@expo-google-fonts/**"/pat), recursive=True)[0]
    subprocess.run([sys.executable, "-m", "fontTools.subset", src, f"--text-file={root/'tools/.chars'}", "--flavor=woff2", "--layout-features=*", f"--output-file={root/'fonts'/(out+'.woff2')}"], check=True)
(root/"tools/.chars").unlink()
