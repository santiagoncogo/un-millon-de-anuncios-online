"""Public, read-only API smoke test. No saved response bodies or identifiers."""
import http.client,json,ssl
host="unmillondeanuncios.online"
def probe(method,path,check):
    c=http.client.HTTPSConnection(host,timeout=12,context=ssl.create_default_context())
    try:
        c.request(method,"/wp-json/"+path,headers={"Accept":"application/json","User-Agent":"UMA-Compatibility/168"})
        r=c.getresponse()
        data=r.read(98304)
        try:
            payload=json.loads(data)
            ok=r.status==200 and check(payload)
            if path=="uma-live/v1/health" and r.status==200 and isinstance(payload,dict):
                print("health", {k:payload.get(k) is True for k in ["initialized","queue","web","public","private","worker","studio_native","receipts"]}, "FCM validated",payload.get("fcm")=="validated")
        except (KeyError,TypeError,ValueError,AttributeError):
            ok=False
        print(method,path,r.status,"valid" if ok else "unconfirmed")
        return ok
    except (OSError,http.client.HTTPException):
        print(method,path,'connection unavailable')
        return False
    finally:
        c.close()

if __name__=='__main__':
    results=[
     probe("OPTIONS","uma-web-notifications/v1/android",lambda a:"POST" in a["methods"]),
     probe('GET','uma-hybrid/v1/home',lambda a:a['success'] is True and a['schema']==1 and bool(a['data']['services'])),
     probe('GET','uma-flutter/v1/revisions',lambda a:a['success'] is True and all(len(a['data'][k])==32 for k in ['home','transport','listings','categories'])),
     probe('OPTIONS','uma-flutter/v1/transport/link',lambda a:'POST' in a['methods']),
     probe('GET','uma-live/v1/health',lambda a:a.get("queue") is True and a.get("initialized") is True)]
    if not all(results): print('::warning::Hay rutas públicas pendientes de confirmar. No se ensayaron escrituras.')
