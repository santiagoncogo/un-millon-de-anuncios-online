import type { Store } from './store';

export interface WelcomeProgress { version: 1; step: number; completed: boolean; country: string }
const KEY='welcome:v1';
const initial=():WelcomeProgress=>({version:1,step:0,completed:false,country:''});
export class WelcomeGuide {
  constructor(private readonly store:Store, private readonly countries:ReadonlySet<string>) {}
  get():WelcomeProgress {
    const value=this.store.getMeta<WelcomeProgress>(KEY);
    if(!value||value.version!==1)return initial();
    return {version:1,step:Number.isInteger(value.step)&&value.step>=0&&value.step<8?value.step:0,
      completed:value.completed===true,country:this.countries.has(value.country)?value.country:''};
  }
  update(patch:Record<string,unknown>):WelcomeProgress {
    const next=this.get();
    if('step' in patch){if(!Number.isInteger(patch.step)||Number(patch.step)<0||Number(patch.step)>7)throw new Error('Paso de bienvenida no válido.');next.step=Number(patch.step);}
    if('completed' in patch){if(typeof patch.completed!=='boolean')throw new Error('Estado de bienvenida no válido.');next.completed=patch.completed;}
    if('country' in patch){if(typeof patch.country!=='string'||(patch.country!==''&&!this.countries.has(patch.country)))throw new Error('Selecciona un país del listado.');next.country=patch.country;}
    this.store.setMeta(KEY,next);return next;
  }
  reset():WelcomeProgress {const next={...initial(),country:this.get().country};this.store.setMeta(KEY,next);return next;}
}
