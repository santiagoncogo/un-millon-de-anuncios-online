"""Read the official publishing page on standard input. Export only field definitions."""
import json
import sys
from pathlib import Path
from lxml import html

doc=html.fromstring(sys.stdin.buffer.read(),parser=html.HTMLParser(encoding="utf-8"))
form=doc.xpath('//form[@id="mv-news-publish-form"]')[0]
fields=[]
for element in form.xpath('.//input[@name]|.//textarea[@name]|.//select[@name]'):
    name=element.get("name")
    kind=element.get("type",element.tag).lower()
    if kind in ("hidden","submit","password","button") or name in {f["name"] for f in fields}:
        continue
    labels=form.xpath('.//label[@for=$target]',target=element.get("id",""))
    if not labels:labels=element.xpath('ancestor::label[1]')
    label=" ".join(" ".join(labels[0].itertext()).split())[:95] if labels else ""
    if labels and element in labels[0].iterdescendants():label=" ".join((labels[0].text or "").split())[:95]
    record={"name":name,"type":kind,"label":label or element.get("placeholder") or name,"required":element.get("required") is not None}
    if kind=="select":
        record["options"]=[{"value":o.get("value","")[:100],"label":" ".join(o.text_content().split())[:120]} for o in element.xpath('.//option')][:500]
    fields.append(record)
out=Path(__file__).resolve().parents[1]/"app/src/main/assets/offline/form.json"
from sync_categories import populate
populate(fields)
out.write_text(json.dumps(fields,ensure_ascii=False,separators=(",",":")),encoding="utf-8")
print("Campos oficiales",len(fields))
