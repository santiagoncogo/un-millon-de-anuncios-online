import { SITE, siteURL } from './security';
export class HTTPError extends Error {
  constructor(public status: number, text: string, public code = '') { super(text); }
}
export class Client {
  constructor(private readonly fetcher: typeof fetch = fetch, private readonly offline = false) {}
  async request(url: string, init: RequestInit = {}, limit = 8_000_000): Promise<{body: Buffer; response: Response}> {
    if (this.offline) throw new HTTPError(0,'Sin conexión. El trabajo permanece guardado en el ordenador.');
    let target = siteURL(url).href;
    const headers = new Headers(init.headers);
    headers.set('User-Agent','UMA-Windows/0.5.0');
    const timeout = AbortSignal.timeout(init.body instanceof FormData ? 5*60_000 : 25_000);
    const signal = init.signal ? AbortSignal.any([init.signal,timeout]) : timeout;
    for (let hop=0;hop<4;hop++) {
      const response = await this.fetcher(target, {...init, headers, signal, redirect:'manual'});
      if ([301,302,303,307,308].includes(response.status)) {
        const location=response.headers.get('location');
        await response.body?.cancel();
        if (!location || (init.method && init.method!=='GET')) throw new HTTPError(response.status,'El servidor redirigió la operación. Revisa la conexión.');
        target=siteURL(new URL(location,target).href).href;
        continue;
      }
      const length=Number(response.headers.get('content-length'));
      if (length>limit) { await response.body?.cancel(); throw new Error('La respuesta supera el tamaño permitido.'); }
      const reader=response.body?.getReader(); const chunks:Buffer[]=[]; let total=0;
      if(reader) while(true) {
        const result=await reader.read(); if(result.done)break;
        total+=result.value.byteLength;
        if(total>limit){await reader.cancel();throw new Error('La respuesta supera el tamaño permitido.');}
        chunks.push(Buffer.from(result.value));
      }
      const body=Buffer.concat(chunks);
      if(response.status===304&&(headers.has('If-None-Match')||headers.has('If-Modified-Since')))return {body,response};
      if(!response.ok) {
        let detail:Record<string,unknown>={};
        try{detail=JSON.parse(body.toString());}catch{}
        if(detail.success===false&&detail.data&&typeof detail.data==='object'&&!Array.isArray(detail.data))detail=detail.data as Record<string,unknown>;
        const text = typeof detail.message==='string' ? detail.message.replace(/<[^>]*>/g,'').slice(0,300) : `El servidor respondió con el código ${response.status}.`;
        throw new HTTPError(response.status,text,String(detail.code||''));
      }
      return {body,response};
    }
    throw new Error('Demasiadas redirecciones del servidor.');
  }
  async json<T=any>(route:string, init:RequestInit={}):Promise<T> {
    const {body,response}=await this.request(new URL(route,SITE).href,init);
    if(!(response.headers.get('content-type')||'').includes('json'))throw new Error('El servidor no devolvió datos válidos.');
    return JSON.parse(body.toString('utf8')) as T;
  }
  api<T=any>(route:string, token:string, options:{method?:string;body?:unknown;signal?:AbortSignal}={}):Promise<T> {
    const headers:Record<string,string>={Accept:'application/json'};
    if(token)headers.Authorization=`Bearer ${token}`;
    let body:BodyInit|undefined;
    if(options.body instanceof FormData)body=options.body;
    else if(options.body!==undefined){headers['Content-Type']='application/json';body=JSON.stringify(options.body);}
    return this.json<T>(`/wp-json/uma-windows/v1/${route}`,{headers,body,method:options.method||'GET',signal:options.signal});
  }
}
