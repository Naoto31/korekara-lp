// 保存先。urlが空の間は、答えはどこにも送られない（画面にもそう出す）
const DB={url:'',key:''};
const LS={get(){try{return JSON.parse(localStorage.getItem('kk-mvp'))||{}}catch(e){return {}}},set(o){try{localStorage.setItem('kk-mvp',JSON.stringify(Object.assign(LS.get(),o)))}catch(e){}}};
const call=async(f,a)=>{const r=await fetch(DB.url+'/rest/v1/rpc/'+f,{method:'POST',headers:{'content-type':'application/json',apikey:DB.key},body:JSON.stringify(a)});if(!r.ok){const e=new Error((await r.json().catch(()=>({}))).message||r.status);e.status=r.status;throw e}const t=await r.text();return t?JSON.parse(t):null};
