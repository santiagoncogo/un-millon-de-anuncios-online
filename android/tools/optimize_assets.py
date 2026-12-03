"""Prepare the packaged WordPress documents. Requires rcssmin and tinycss2."""
import hashlib
import json
from pathlib import Path
import rcssmin
import tinycss2

ROOT=Path(__file__).resolve().parents[1]/"app/src/main/assets/offline"

def optimize():
    css=ROOT/"wordpress.css"
    before=css.stat().st_size
    rules=tinycss2.parse_stylesheet(css.read_text("utf8"),skip_comments=True,skip_whitespace=True)
    seen=set()
    kept=[]
    for rule in reversed(rules):
        if rule.type=="error":
            continue
        content=rule.serialize()
        if rule.type=="qualified-rule":
            digest=hashlib.sha256(content.encode()).digest()
            if digest in seen:continue
            seen.add(digest)
        kept.append(content)
    css.write_text(rcssmin.cssmin("\n".join(reversed(kept))),encoding="utf8")
    bundle=ROOT/"bundle.json"
    data=json.loads(bundle.read_text("utf8"))
    sections=ROOT/"pages";sections.mkdir(exist_ok=True)
    for key,markup in data['pages'].items():
        if isinstance(markup,str) and markup:
            (sections/(key+".html")).write_text(markup,encoding="utf8")
    data['pages']={k:True for k in data['pages']}
    data['bytes']=sum(p.stat().st_size for p in ROOT.rglob("*") if p.is_file() and p!=bundle)
    bundle.write_text(json.dumps(data,ensure_ascii=False,separators=(",",":")),encoding="utf8")
    print("CSS",before,"→",css.stat().st_size,"bytes. Índice inicial",bundle.stat().st_size,"bytes.",flush=True)

if __name__=="__main__":
    optimize()
