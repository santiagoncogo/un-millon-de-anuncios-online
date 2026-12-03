"""Cache the site's public category choices alongside the sanitized publishing form."""
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
from urllib.request import urlopen

def populate(fields):
    categories=next(f for f in fields if f['name']=='category_id')['options']
    children=next(f for f in fields if f['name']=='subcategory_id')
    def fetch(category):
        ident=category['value']
        with urlopen("https://unmillondeanuncios.online/wp-json/mv-news/v1/categories/"+ident+"/children",timeout=30) as response:
            values=json.loads(response.read(200000))
        return ident,[{'value':str(int(v['id'])),'label':str(v['name'])[:120]} for v in values if int(v['id'])>0]
    with ThreadPoolExecutor(max_workers=4) as pool:
        children['byCategory']=dict(pool.map(fetch,[c for c in categories if c['value'].isdigit()]))
    print(sum(len(items) for items in children['byCategory'].values()),"subcategorías",flush=True)

if __name__=="__main__":
    target=Path(__file__).resolve().parents[1]/'app/src/main/assets/offline/form.json'
    fields=json.loads(target.read_text('utf8'))
    populate(fields)
    target.write_text(json.dumps(fields,ensure_ascii=False,separators=(',',':')),encoding='utf8')
