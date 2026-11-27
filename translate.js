/* Runtime UI preview. Never calls Tauri IPC, never replaces DOM elements. */
(function (dict) {
  'use strict';
  if (location.hostname !== 'tauri.localhost' && location.protocol !== 'tauri:') return {status:'wrong-origin'};
  const key = '__VIL_CN_PREVIEW_04__';
  if (window[key]) return {status:'already-active', count:window[key].count};
  const has = s => Object.prototype.hasOwnProperty.call(dict,s);
  // Only exact UI phrases. Exact phrases and narrowly scoped numeric/hardware status templates. Never edit input values, logs or project descriptions.
  const blocked = 'pre,code,kbd,samp,textarea,script,style,svg,[contenteditable]:not([contenteditable="false"]),[data-selectable],.font-mono,a[href], [role="log"], [role="textbox"]';
  const allowed = 'button,label,h1,h2,h3,h4,dt,legend,[role="tab"],[role="menuitem"],[role="option"],[role="switch"],[role="tooltip"],nav,[data-sonner-toast],section .min-w-0.flex-1 > .text-body.text-fg,section .min-w-0.flex-1 > .text-secondary.text-fg-3,section > div > div > p.text-secondary,th,p.text-body.text-fg-3,p.text-body.text-fg-2,p.text-body.text-fg,p.text-secondary.text-fg-3,p.text-caption.text-fg-3,p.text-caption.text-fg-4,p.text-caption.text-fg-2,span.shrink-0.text-body.text-fg,span.text-secondary.text-fg-3,span.inline-flex.items-center.gap-1,[role="combobox"],[role="dialog"] button';
  const attrs = ['title','aria-label','placeholder'];
  let count = 0;
  function replace(s, p) {
    const k=s.trim();
    if (has(k)) return s.replace(k,dict[k]);
    // Templates restricted to known launcher status nodes and numeric/tool/vendor values.
    if (!p || !p.matches('p.text-caption.text-fg-3,p.text-body.text-fg-3,section .min-w-0.flex-1 > .text-body.text-fg,span.truncate.text-caption,span.flex.truncate.text-caption')) return s;
    let m;
    if ((m=k.match(/^(Above|Close to|Below) the (\d+(?:\.\d+)? GB) the author reported$/))) return s.replace(k,({'Above':'高于','Close to':'接近','Below':'低于'}[m[1]])+'作者报告的 '+m[2]);
    if ((m=k.match(/^(\d+) threads\. Builds don't say which processor they need$/))) return s.replace(k,m[1]+' 线程。构建未注明所需处理器。');
    if ((m=k.match(/^Made for (AMD|NVIDIA|Intel)(?: and (AMD|NVIDIA|Intel))? cards$/))) return s.replace(k,'适用于 '+m[1]+(m[2]?' 和 '+m[2]:'')+' 显卡');
    if ((m=k.match(/^Render scale (\d+)%$/))) return s.replace(k,'渲染比例 '+m[1]+'%');
    if ((m=k.match(/^Missing ((?:Git|Rust|C\+\+ build tools)(?:, (?:Git|Rust|C\+\+ build tools))*)$/))) return s.replace(k,'缺少 '+m[1]);
    if ((m=k.match(/^Installing needs ((?:Git|Rust|C\+\+ build tools)(?:, (?:Git|Rust|C\+\+ build tools))*)\.$/))) return s.replace(k,'安装需要 '+m[1]+'。');
    return s;
  }
  function text(n) {
    const p=n.parentElement;
    if (!p || p.closest(blocked) || !p.closest(allowed)) return;
    const v=replace(n.nodeValue,p); if (v!==n.nodeValue) { n.nodeValue=v; count++; }
  }
  function attributes(el) {
    if (el.closest(blocked)) return;
    if (!el.closest(allowed) && !el.matches('input,[role="combobox"],[role="tablist"]')) return;
    for (const a of attrs) { const s=el.getAttribute(a); if(s!==null){const v=replace(s);if(v!==s){el.setAttribute(a,v);count++;}} }
  }
  function scan(root) {
    if(root.nodeType===3){text(root);return;}
    if(root.nodeType!==1)return;
    attributes(root);
    const walker=document.createTreeWalker(root,NodeFilter.SHOW_ELEMENT|NodeFilter.SHOW_TEXT,{acceptNode(n){return n.nodeType===1&&n.matches(blocked)?NodeFilter.FILTER_REJECT:NodeFilter.FILTER_ACCEPT;}});
    while(walker.nextNode()){const n=walker.currentNode;if(n.nodeType===3)text(n);else attributes(n);}
  }
  if(!document.body) return {status:'not-ready'};
  scan(document.body);
  const observer=new MutationObserver(records=>{
    for(const r of records){if(r.type==='characterData')text(r.target);else if(r.type==='attributes')attributes(r.target);else for(const n of r.addedNodes)scan(n);}
  });
  observer.observe(document.body,{subtree:true,childList:true,characterData:true,attributes:true,attributeFilter:attrs});
  window[key]={get count(){return count;}, stop(){observer.disconnect();delete window[key];}};
  return {status:'active',count};
})
