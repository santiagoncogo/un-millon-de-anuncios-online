import type { Client } from './network';
import type { Store } from './store';

export interface CountryCount { code:string; name:string; views:number; sessions:number }
export interface Totals { views:number; sessions:number; countries:CountryCount[]; ads:number|null }
export interface PublicCounts { captured:number; periods:{all:Totals;'24h':Totals} }
function count(value:unknown):number {
  if(typeof value!=='number'||!Number.isSafeInteger(value)||value<0)throw new Error('El servidor devolvió un contador no válido.');
  return value;
}
export function publicCounts(metrics:any, ads:any):PublicCounts {
  const captured=Date.parse(metrics?.generated_at);
  if(metrics?.schema!==1||metrics.status!=='ready'||!Number.isFinite(captured))throw new Error('Estadísticas públicas no disponibles.');
  function period(key:'all'|'24h'):Totals {
    const item=metrics.periods?.[key];
    if(item?.available!==true||!Array.isArray(item.countries)||item.countries.length>300)throw new Error('Periodo incompleto.');
    const countries=item.countries.map((r:any)=>{
      if(typeof r.code!=='string'||typeof r.name!=='string')throw new Error('País no válido.');
      return {code:r.code.slice(0,8),name:String(r.search_country||r.name).slice(0,100),views:count(r.views),sessions:count(r.sessions)};
    });
    const adCount=ads?.values?.['ads-'+key];
    return {views:count(item.views),sessions:count(item.sessions),countries,ads:ads?.schema===1&&Number.isSafeInteger(adCount)&&adCount>=0?adCount:null};
  }
  return {captured,periods:{all:period('all'),'24h':period('24h')}};
}
export async function refreshCounts(client:Client,store:Store,signal:AbortSignal):Promise<void> {
  const [metrics,ads]=await Promise.all([client.json('/wp-json/umawe/v1/metrics',{signal}),client.json('/wp-json/uma/v1/public-metrics',{signal})]);
  const result=publicCounts(metrics,ads), previous=store.getMeta<PublicCounts>('publicCounts');
  if(!previous||result.captured>=previous.captured)store.setMeta('publicCounts',result);
}
