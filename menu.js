// スマホのメニュー。外を押す、リンクを押す、Escで閉じる
const b=document.querySelector('.mb'),h=document.querySelector('.head'),set=o=>{h.classList.toggle('open',o);b.setAttribute('aria-expanded',o)};
b.addEventListener('click',()=>set(!h.classList.contains('open')));
document.addEventListener('click',e=>{if(!e.target.closest('.mb')&&(!e.target.closest('.head nav')||e.target.closest('a')))set(false)});
document.addEventListener('keydown',e=>{if(e.key=='Escape'&&h.classList.contains('open')){set(false);b.focus()}});
