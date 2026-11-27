/*
 * FWIR ATLAS — 01
 * Local-first, dependency-free exploration of FUDD Workflow IR v0.1.
 * No fetch(), analytics, external font, or CDN. All uploaded data stays in this browser tab.
 * Visual layers: SVG graph + Canvas minimap + semantic HTML panels.
 */
function bindAtlas(root) {
  'use strict';

  const $ = (id) => root.querySelector("#" + CSS.escape(id));
  const qsa = (sel, el=root) => Array.from(el.querySelectorAll(sel));
  const esc = (v) => String(v ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const truncate = (v,n=95) => {const s=String(v??'');return s.length>n?s.slice(0,n-1)+'…':s};
  const fmtNum = (n) => (Number(n)||0).toLocaleString();
  const arr = (a) => Array.isArray(a) ? a : [];
  const obj = (o) => o && typeof o==='object' && !Array.isArray(o) ? o : {};
  const pretty = (v) => JSON.stringify(v,null,2);
  const blankish = v => v === undefined || v === null || v === '';
  const nice = (v) => String(v??'').replace(/[_-]+/g,' ').replace(/\b\w/g,c=>c.toUpperCase());
  const isControl = (n) => ['approval','terminal','fanout'].includes(n.kind)||/approve|reconcile|fail|no-data|decision|verify|request|fallback/.test(n.id);
  const NS='http://www.w3.org/2000/svg';
  const mkSvg=(tag,attrs={},text) => {const el=document.createElementNS(NS,tag); for(const [k,v] of Object.entries(attrs)) if(v!==undefined && v!==null)el.setAttribute(k,String(v)); if(text!==undefined)el.textContent=text;return el;};
  const pad=(n)=>String(n);
  const kindColors={capability:'var(--blue)',pure:'var(--purple)',approval:'var(--amber)',terminal:'var(--green)',fanout:'var(--cyan)',composite:'var(--cyan)'};

  const S={
    raw:null,rawText:'',norm:null,jsonFilename:'',sourceFilename:'',sourceText:'',sourceLines:[],view:'map',graphMode:'stages',
    selected:null,filter:'',onlyControl:false,libCategory:'capabilities',libFilter:'',issueFilter:'all',sourceSection:null,
    graph:{nodes:[],edges:[],width:800,height:700,byId:new Map(),bounds:null},
    cam:{x:38,y:34,z:1},pan:null,pointers:new Map(),pinch:null,anim:null,tooltipNode:null,toastTimer:null,
    draggingFile:0,viewVersion:0
  };
  const lifecycle = new AbortController();
  const listen = (el, event, fn, opts={}) => el.addEventListener(event,fn,{...opts,signal:lifecycle.signal});
  const $graph=$('graphSVG'),$graphRoot=$('graphRoot'),$mini=$('miniMap');

  // ------------------------- Import & normalization --------------------------
  function phaseRank(key){
    const k=String(key??'unassigned');
    if(k==='trigger')return -2;
    if(k==='tool-extension')return 1.2;
    if(/^\d+$/.test(k))return Number(k);
    return ({'closing':90,'after-run':91,'schedule':92,'termination':99,'unassigned':98})[k]??95;
  }
  function phaseLabel(k){
    if(/^\d+$/.test(String(k)))return 'Step '+k;
    const names={'trigger':'Entry & dispatch','tool-extension':'Connector extension','after-run':'After delivery','schedule':'Recurring presets','termination':'Terminal outcomes','closing':'Closing actions','unassigned':'Other'};
    return names[k]||nice(k);
  }
  function normalize(raw){
    if(!raw||typeof raw!=='object'||!raw.root||!Array.isArray(raw.root.states)) throw Error('This file does not contain root.states, required by the supplied FWIR v0.1 specimens.');
    const defs=raw.root.states;
    if(defs.length>6000)throw Error('This file contains more than 6,000 states; this prototype limits the graph to 6,000 states.');
    const nodes=defs.map((st,index)=>({
      id:String(st.identity??`unidentified-${index}`),label:String(st.label||st.identity||`State ${index+1}`),kind:String(st.body?.kind||'unknown'),
      phase:String(st.metadata?.sourceStep??'unassigned'),index,raw:st,body:obj(st.body),cases:arr(st.cases),routes:arr(st.routes),
      provenance:arr(st.provenance),inputs:[],outputs:[], x:0,y:0,w:232,h:76
    }));
    const byId=new Map(nodes.map(n=>[n.id,n]));
    if(byId.size!==nodes.length)throw Error("Duplicate state identities are not supported.");
    const edges=[];
    for (const n of nodes)for(const [i,r] of n.routes.entries()){
      const target=r?.control?.target||r?.target||{};
      if(target.kind==='goto'||(!target.kind&&target.state)){
        const dest=String(target.state??'');
        edges.push({src:n.id,dst:dest,handoff:String(r.on??''),route:r,index:i,missing:!byId.has(dest)});
        n.outputs.push(dest);
        const d=byId.get(dest);if(d)d.inputs.push(n.id);
      }
    }
    const groupMap=new Map();
    for(const n of nodes){if(!groupMap.has(n.phase))groupMap.set(n.phase,[]);groupMap.get(n.phase).push(n);}
    const phases=[...groupMap.keys()].sort((a,b)=>phaseRank(a)-phaseRank(b));
    const library={
      capabilities:arr(raw.capabilities),policies:arr(raw.policies),predicates:arr(raw.predicates),invariants:arr(raw.invariants),
      knowledge:arr(raw.knowledge),dependencies:arr(raw.dependencies),schemas:Object.entries(obj(raw.schemaCatalog?.$defs)).map(([name,value])=>({id:name,...obj(value)})),
      signals:arr(raw.contract?.signalSchemas),operations:arr(raw.pureOperations),sources:arr(raw.extensions?.sourceCatalog),batches:arr(raw.extensions?.parallelBatches)
    };
    return {raw,nodes,byId,edges,phases,groupMap,library,issues:arr(raw.validation?.issues),
      initial:String(raw.root.initial??''),title:String(raw.identity?.displayName||raw.identity?.name||'Untitled workflow'),
      name:String(raw.identity?.name||'unknown'),phaseCount:phases.length};
  }
  function fileType(file){return /\.json$/i.test(file.name)||file.type==='application/json'?'json':/\.(md|markdown|txt)$/i.test(file.name)?'md':'unknown';}
  async function loadFile(file){
    if(!file)return;
    if(file.size>25*1024*1024){toast('File exceeds 25 MB limit.');return;}
    const type=fileType(file);
    if(type==='unknown'){toast('Choose a .json workflow or .md/.txt source file.');return;}
    try{
      const contents=await file.text();
      if(type==='json'){
        const parsed=JSON.parse(contents);const norm=normalize(parsed);
        stopTrace(); S.graphMode="stages"; S.sourceHashStatus="no_source"; S.raw=parsed;S.rawText=contents;S.norm=norm;S.jsonFilename=file.name;
        $("modeStages").classList.add("active"); $("modeNetwork").classList.remove("active"); $("graphModeTitle").textContent="Sequential structure"; $("graphModeNote").textContent="Drag to pan · scroll or pinch to zoom · select a state";
        S.sourceText='';S.sourceLines=[];S.sourceFilename='';S.sourceSection=null;S.libFilter='';S.filter='';S.onlyControl=false;S.issueFilter='all';
        $('stateSearch').value=''; $('fileName').textContent=file.name; $('fileBadge').title=file.name;
        S.selected=norm.nodes.length?{type:'state',id:norm.byId.has(norm.initial)?norm.initial:norm.nodes[0]?.id}:null;
        renderMain(); switchView('map');
        requestAnimationFrame(()=>{drawGraph(true);focusState(S.selected?.id,false);});
        toast('Loaded '+file.name+' · '+norm.nodes.length+' states · '+norm.edges.length+' routes');
      }else{
        S.sourceText=contents.replace(/\r\n?/g,'\n');S.sourceLines=S.sourceText.split('\n');S.sourceFilename=file.name;
        if(!S.norm){toast('Source loaded; import its FWIR JSON to explore linked semantics.');return;}
        if(S.view==='source')renderDataView();renderInspector();
        toast('Original Markdown attached · '+S.sourceLines.length+' lines · local only');
      }
    }catch(e){toast('Could not open file: '+String(e.message||e));}
  }
  function initDrop(){
    const show=()=>{$('dragIndicator').classList.add('visible');};
    const hide=()=>{$('dragIndicator').classList.remove('visible');};
    listen(root,'dragenter',e=>{if(e.dataTransfer?.types?.includes('Files')){e.preventDefault();S.draggingFile++;show();}});
    listen(root,'dragover',e=>{if(e.dataTransfer?.types?.includes('Files')){e.preventDefault();e.dataTransfer.dropEffect='copy';show();}});
    listen(root,'dragleave',e=>{e.preventDefault();S.draggingFile=Math.max(0,S.draggingFile-1);if(!S.draggingFile)hide();});
    listen(root,'drop',e=>{e.preventDefault();S.draggingFile=0;hide();const files=Array.from(e.dataTransfer?.files||[]);const json=files.find(f=>fileType(f)==='json');const md=files.find(f=>fileType(f)==='md');(async()=>{if(json)await loadFile(json);if(md)await loadFile(md);})();});
  }
  function toast(message){
    const e=$('toast');e.textContent=message;e.classList.add('show');clearTimeout(S.toastTimer);S.toastTimer=setTimeout(()=>e.classList.remove('show'),3500);
  }

  // --------------------------- Selection and navigation ----------------------
  function select(type,id,opt={}){
    if(!S.norm)return;
    const item=resolve(type,id);
    if(item===undefined||item===null)return;
    S.selected={type,id};
    renderInspector();
    if(type==='state'){
      updateGraphSelection();renderStateList();
      if(opt.focus!==false&&S.view==='map')focusState(id,true);
    }
    if(opt.view&&S.view!==opt.view)switchView(opt.view);
    if(window.innerWidth<=1020&&opt.showInspector!==false){$('leftPanel').classList.remove('open');$('rightPanel').classList.add('open');}
  }
  function resolve(type,id){
    if(!S.norm)return null;
    if(type==='state')return S.norm.byId.get(id)?.raw;
    if(type==='workflow')return S.raw;
    if(type==='issue')return S.norm.issues[Number(id)];
    if(type==='sourceSection')return arr(S.raw.provenance?.sourceCoverage)[Number(id)];
    if(type==='extension')return S.raw.extensions?.[id];
    if(type==='extensions')return libraryItems('extensions')[Number(id)];
    if(type==='edge')return S.graph.edges.find(e=>e.key===id)||null;
    const list=S.norm.library[type]; if(Array.isArray(list))return list[Number(id)];
    return null;
  }
  function sourceRanges(o){
    const p=o?.provenance;
    if(Array.isArray(p))return p;
    if(p&&typeof p==='object'&&p.sourceRevision)return [p];
    return [];
  }
  function gotoSource(p){
    if(!S.norm)return;
    const line=Number(p?.startLine||0);
    if(line){
      const ranges=arr(S.raw.provenance?.sourceCoverage);const pos=ranges.findIndex(v=>{const [a,b]=arr(v.lines);return line>=a&&line<=b;});
      S.sourceSection=pos>=0?pos:null;
    }
    switchView('source');
    if(line){requestAnimationFrame(()=>{
      const e=$('source-line-'+line);
      e?.scrollIntoView({block:'center',behavior:'smooth'});
      if(e){e.classList.add('active-range');setTimeout(()=>e.classList.remove('active-range'),2000);}
    });}
  }
  function closeMobile(){ $('leftPanel').classList.remove('open'); if(window.innerWidth<=1020)$('rightPanel').classList.remove('open'); }
  function switchView(view){
    if(!S.norm&&view!=='map')return;
    S.view=view;
    qsa('.view-tab').forEach(b=>b.classList.toggle('active',b.dataset.view===view));
    $('emptyState').classList.toggle('hidden',!!S.norm);
    $('graphContainer').classList.toggle('hidden',!S.norm||view!=='map');
    $('dataView').classList.toggle('hidden',!S.norm||view==='map');
    if(S.norm&&view==='map')requestAnimationFrame(()=>{drawGraph(false);renderMinimap();});
    else if(S.norm)renderDataView();
    closeMobile();
  }
  function renderMain(){
    const n=S.norm;if(!n)return;
    $('workflowTitle').textContent=n.title;
    $('workflowSubtitle').textContent=`${n.name} · ${S.raw.identity?.domain||'unclassified'} · ${S.raw.source?.originalName||S.raw.source?.uploadedFilename||'source'}`;
    $('recordStatus').textContent=String(S.raw.representationStatus||'unclassified').replace(/_/g,' ').toUpperCase();
    $('versionLabel').textContent=S.raw.schema||'FWIR';
    $('statStates').textContent=fmtNum(n.nodes.length);
    $('statStateSub').textContent=n.phases.length+' structural groups';
    $('statRoutes').textContent=fmtNum(n.edges.length);
    $('statCaps').textContent=fmtNum(n.library.capabilities.length);
    $('statPolicies').textContent=fmtNum(n.library.policies.length);
    const blockers=n.issues.filter(i=>['blocking','error','critical'].includes(String(i.severity).toLowerCase())).length;
    $('statBlockers').textContent=blockers;
    $('statBlockers').classList.toggle('warn',blockers>0);
    $('leftCount').textContent=n.nodes.length+' states';
    $('auditBadge').textContent=n.issues.length;
    $('statusMessage').textContent=(S.raw.validation?.releaseEligible?'Release eligible':'Draft / validation pending')+' · processed locally';
    $('statusDot').classList.toggle('bad',!S.raw.validation?.releaseEligible);
    $('stateHint').textContent=`${n.edges.length} routes · ${n.issues.length} recorded issues · ${n.phases.length} stages`;
    renderStateList();renderInspector();
    $('emptyState').classList.add('hidden');$('graphContainer').classList.remove('hidden');
  }
  function renderStateList(){
    const n=S.norm;if(!n)return;
    const query=S.filter.trim().toLowerCase();
    const show=(v)=>!S.onlyControl||isControl(v);
    const match=(v)=>!query||[v.id,v.label,v.kind,v.phase,JSON.stringify(v.body)].join(' ').toLowerCase().includes(query);
    const groups=n.phases.map(p=>[p,arr(n.groupMap.get(p)).filter(v=>show(v)&&match(v))]).filter(([,xs])=>xs.length);
    const total=groups.reduce((s,[,xs])=>s+xs.length,0);
    $('stateMatchCount').textContent=total===n.nodes.length?'':total+' / '+n.nodes.length;
    const html=groups.map(([p,xs])=>`<div class="stage-group"><div class="stage-heading"><span>${esc(phaseLabel(p))}</span><span>${xs.length}</span></div>${xs.map(v=>`<button class="state-row ${S.selected?.type==='state'&&S.selected.id===v.id?'active':''}" data-action="state" data-id="${esc(v.id)}" data-kind="${esc(v.kind)}"><span class="node-mark"></span><span style="min-width:0;flex:1"><span class="row-label">${esc(v.label)}</span><span class="row-foot mono">${esc(v.id)}</span></span><span class="row-count">${v.routes.length}</span></button>`).join('')}</div>`).join('');
    $('stateList').innerHTML=html||'<div class="nothing-found">No matching states.</div>';
  }

  // --------------------------- Graph construction -----------------------------
  const GRAPH={W:232,H:76,LANE:284,GAP:22,ROW:96,PAD:60,HEAD:90};
  function layoutStages(){
    const n=S.norm, byId=n.byId, groups=n.phases.map(p=>[p,n.groupMap.get(p)]);
    let maxRows=0;
    for (const [gi,[p,items]] of groups.entries()){
      const each=arr(items);maxRows=Math.max(maxRows,each.length);
      for(const [i,v] of each.entries()){
        v.w=GRAPH.W;v.h=GRAPH.H;
        v.x=GRAPH.PAD+gi*GRAPH.LANE;
        v.y=GRAPH.HEAD+i*GRAPH.ROW;
      }
    }
    S.graph.width=Math.max(720,GRAPH.PAD*2+groups.length*GRAPH.LANE);
    S.graph.height=Math.max(520,GRAPH.HEAD+maxRows*GRAPH.ROW+80);
    S.graph.phasePositions=groups.map(([p,items],i)=>({id:p,x:GRAPH.PAD+i*GRAPH.LANE-16,w:GRAPH.LANE-16,y:28,h:S.graph.height-44,count:items.length}));
  }
  function layoutNetwork(){
    const n=S.norm;const nodes=n.nodes;
    const M=nodes.length,N=M||1;
    const s = Math.max(1,Math.sqrt(N/38));
    const R = 610*s;
    for(let i=0;i<M;i++){
      const v=nodes[i],angle=i*2.3999632,rad=(0.35+Math.sqrt((i+.4)/N))*R;
      v.w=168;v.h=58;
      v.x=Math.cos(angle)*rad+(i%5)*17;
      v.y=Math.sin(angle)*rad;
    }
    // Deterministic force layout. No remote D3 dependency or random numbers.
    const links=new Map();
    for (const e of n.edges){if(e.src===e.dst||!n.byId.has(e.dst))continue;const k=[e.src,e.dst].sort().join('|');links.set(k,[e.src,e.dst]);}
    const pairs=[...links.values()];
    for(let t=0;t<220;t++){
      const cool=(1-t/220)*.57+.04;
      const forces=nodes.map(()=>({x:0,y:0}));
      for(let i=0;i<M;i++)for(let j=i+1;j<M;j++){
        const a=nodes[i],b=nodes[j],dx=a.x-b.x,dy=a.y-b.y,ds=dx*dx+dy*dy+120;
        const f=Math.min(50,230000/ds)/Math.sqrt(ds);
        forces[i].x+=dx*f;forces[i].y+=dy*f;
        forces[j].x-=dx*f;forces[j].y-=dy*f;
      }
      for(const [a,b] of pairs){const sa=n.byId.get(a),sb=n.byId.get(b); if(!sa||!sb)continue;
        const ia=sa.index,ib=sb.index,dx=sb.x-sa.x,dy=sb.y-sa.y,dist=Math.sqrt(dx*dx+dy*dy)||1;
        const attract=(dist-220)*.012;
        const ux=dx/dist*attract,uy=dy/dist*attract;
        forces[ia].x+=ux;forces[ia].y+=uy;forces[ib].x-=ux;forces[ib].y-=uy;
      }
      for(let i=0;i<M;i++){
        const v=nodes[i];
        forces[i].x-=v.x*.0035; forces[i].y-=v.y*.0035;
        v.x+=Math.max(-22,Math.min(22,forces[i].x))*cool;
        v.y+=Math.max(-22,Math.min(22,forces[i].y))*cool;
      }
    }
    const minX=Math.min(...nodes.map(v=>v.x)),minY=Math.min(...nodes.map(v=>v.y));
    for(const v of nodes){v.x+=70-minX;v.y+=80-minY;}
    S.graph.width=Math.max(750,...nodes.map(v=>v.x+v.w+90));
    S.graph.height=Math.max(680,...nodes.map(v=>v.y+v.h+90));
    S.graph.phasePositions=[];
  }
  function edgeGroups(){
    const m=new Map();
    for (const e of S.norm.edges){
      if(e.missing)continue;
      const k=e.src+'\u0001'+e.dst;
      if(!m.has(k))m.set(k,{key:k,src:e.src,dst:e.dst,handoffs:[],routes:[]});
      m.get(k).handoffs.push(e.handoff);m.get(k).routes.push(e.route);
    }
    return [...m.values()];
  }
  function svgCurvedEdge(a,b,ordinal){
    let sx,sy,tx,ty;
    const dx=b.x-a.x,dy=b.y-a.y;
    if(S.graphMode==='network'){
      const cx=a.x+a.w/2,cy=a.y+a.h/2,c2x=b.x+b.w/2,c2y=b.y+b.h/2;
      const ux=c2x-cx,uy=c2y-cy;
      if(Math.abs(ux)>(Math.abs(uy)*1.4)){sx=ux>0?a.x+a.w:a.x;tx=ux>0?b.x:b.x+b.w;sy=cy;ty=c2y;}
      else{sx=cx;tx=c2x;sy=uy>0?a.y+a.h:a.y;ty=uy>0?b.y:b.y+b.h;}
      const delta=Math.hypot(tx-sx,ty-sy)||1;
      const nx=-(ty-sy)/delta,ny=(tx-sx)/delta;
      const bend=Math.min(48,delta*.07);
      const mx=(sx+tx)/2+nx*bend,my=(sy+ty)/2+ny*bend;
      return `M ${sx} ${sy} Q ${mx} ${my} ${tx} ${ty}`;
    }
    if(dx>=250){
      sx=a.x+a.w;sy=a.y+a.h/2;tx=b.x;ty=b.y+b.h/2;
      const bend=Math.max(55,Math.min(140,Math.abs(tx-sx)*.44));
      return `M ${sx} ${sy} C ${sx+bend} ${sy}, ${tx-bend} ${ty}, ${tx} ${ty}`;
    }
    if(dx>-45 && Math.abs(dy)>9){
      sx=a.x+a.w/2;sy=dy>0?a.y+a.h:a.y;tx=b.x+b.w/2;ty=dy>0?b.y:b.y+b.h;
      const mid=(sy+ty)/2;
      return `M ${sx} ${sy} C ${sx+45} ${mid}, ${tx+45} ${mid}, ${tx} ${ty}`;
    }
    if(a.id===b.id){
      sx=a.x+a.w;sy=a.y+a.h*.3;
      return `M ${sx} ${sy} C ${sx+80} ${sy-70}, ${sx+95} ${sy+90}, ${sx} ${sy+27}`;
    }
    sx=a.x+a.w*.65;sy=a.y+a.h;tx=b.x+b.w*.35;ty=b.y+b.h;
    const bottom=Math.max(sy,ty)+70+(ordinal%4)*13;
    return `M ${sx} ${sy} C ${sx} ${bottom}, ${tx} ${bottom}, ${tx} ${ty}`;
  }
  function drawGraph(reset=false){
    if(!S.norm||S.view!=='map')return;
    if(S.graphMode==='network')layoutNetwork();else layoutStages();
    const g=$graphRoot;g.replaceChildren();
    const stages=mkSvg('g',{'class':'stages-layer'});
    for(const p of S.graph.phasePositions){
      const rect=mkSvg('rect',{x:p.x,y:p.y,width:p.w,height:p.h,rx:16,'class':'stage-rect'});
      stages.append(rect);
      stages.append(mkSvg('text',{x:p.x+14,y:p.y+24,'class':'stage-title'},phaseLabel(p.id).toUpperCase()));
      stages.append(mkSvg('text',{x:p.x+14,y:p.y+43,'class':'stage-count-svg'},p.count+' STATES'));
    }
    g.append(stages);
    const edges=mkSvg('g',{'class':'edges-layer'}),nodes=mkSvg('g',{'class':'nodes-layer'});
    S.graph.edges=edgeGroups();
    for(const [i,e] of S.graph.edges.entries()){
      const a=S.norm.byId.get(e.src),b=S.norm.byId.get(e.dst);if(!a||!b)continue;
      const path=mkSvg('path',{d:svgCurvedEdge(a,b,i),'class':'edge','data-src':e.src,'data-dst':e.dst,'data-key':e.key,'stroke-linecap':'round'});
      path.addEventListener('click',ev=>{ev.stopPropagation();select('edge',e.key,{focus:false});});
      path.addEventListener('mouseenter',ev=>showGraphTip(ev,`${a.label} → ${b.label}`,e.handoffs.join(' · ')));
      path.addEventListener('mousemove',positionGraphTip);
      path.addEventListener('mouseleave',hideGraphTip);
      edges.append(path);
      const hit=mkSvg('path',{d:path.getAttribute('d'),'class':'edge-hit','aria-label':'Inspect routes from '+e.src+' to '+e.dst});
      hit.addEventListener('click',ev=>{ev.stopPropagation();select('edge',e.key,{focus:false});});
      hit.addEventListener('mouseenter',ev=>showGraphTip(ev,`${a.label} → ${b.label}`,e.handoffs.join(' · ')));
      hit.addEventListener('mousemove',positionGraphTip);
      hit.addEventListener('mouseleave',hideGraphTip);
      edges.append(hit);e.el=path;
    }
    g.append(edges);
    for(const n of S.norm.nodes){
      const w=n.w,h=n.h;
      const node=mkSvg('g',{transform:`translate(${n.x},${n.y})`,'class':'node-group','data-id':n.id,tabindex:0,role:'button','aria-label':`State: ${n.label}. ${n.routes.length} outgoing routes.`});
      const rect=mkSvg('rect',{x:0,y:0,width:w,height:h,rx:11,'class':'node-rect'});node.append(rect);
      node.append(mkSvg('rect',{x:0,y:12,width:3,height:h-24,rx:2,'class':'node-accent '+n.kind}));
      const pad=13;
      node.append(mkSvg('text',{x:pad,y:19,'class':'node-type'},n.kind.toUpperCase()));
      const text=wrapLabel(n.label,S.graphMode==='network'?23:30,2);
      text.forEach((t,i)=>node.append(mkSvg('text',{x:pad,y:37+i*14,'class':'node-title'},t)));
      if(S.graphMode!=='network'){
        node.append(mkSvg('text',{x:pad,y:h-8,'class':'node-id'},truncate(n.id,30)));
        node.append(mkSvg('text',{x:w-13,y:19,'text-anchor':'end','class':'node-badge'},String(n.routes.length)+' ↗'));
      }
      node.addEventListener('click',e=>{e.stopPropagation();select('state',n.id,{focus:false});});
      node.addEventListener('keydown',e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();select('state',n.id,{focus:true});}});
      node.addEventListener('mouseenter',e=>{showGraphTip(e,n.label,`${n.kind} · ${n.cases.length} cases · ${n.routes.length} routes`);});
      node.addEventListener('mousemove',positionGraphTip);
      node.addEventListener('mouseleave',hideGraphTip);
      nodes.append(node);n.el=node;
    }
    g.append(nodes);
    if(reset){
      S.cam={x:36,y:42,z:1};
    }
    setCamera();updateGraphSelection();renderMinimap();
  }
  function wrapLabel(t,max=30,lines=2){
    t=String(t).trim();if(t.length<=max)return [t];
    const words=t.split(/\s+/),out=[],buff=[];
    for(const word of words){
      if(buff.join(' ').length+word.length+1>max && buff.length){out.push(buff.join(' '));buff.length=0;}
      buff.push(word);
      if(out.length>=lines-1)break;
    }
    const consumed=out.join(' ').length+(out.length?1:0);
    const rem=t.slice(consumed);
    out.push(truncate(rem,max));
    return out.slice(0,lines);
  }
  function updateGraphSelection(){
    if(!S.norm||S.view!=='map')return;
    const id=S.selected?.type==='state'?S.selected.id:null;
    const active=id?S.norm.byId.get(id):null;
    for(const n of S.norm.nodes){
      if(!n.el)continue;
      n.el.classList.toggle('selected',n.id===id);
      n.el.classList.toggle('neighbor',!!active&&(active.inputs.includes(n.id)||active.outputs.includes(n.id)));
      n.el.classList.toggle('muted',!!active&&n.id!==id&&!active.inputs.includes(n.id)&&!active.outputs.includes(n.id));
    }
    for(const e of S.graph.edges){
      if(!e.el)continue;
      e.el.classList.toggle('outbound',!!id&&e.src===id);
      e.el.classList.toggle('inbound',!!id&&e.dst===id);
      e.el.classList.toggle('dimmed',!!id&&e.src!==id&&e.dst!==id);
    }
    $('btnFocus').disabled=!active;
  }

  // ---------------------------- Camera & minimap -----------------------------
  function viewport(){const r=$graph.getBoundingClientRect();return {w:Math.max(1,r.width),h:Math.max(1,r.height)};}
  function setCamera(){
    $graphRoot.setAttribute('transform',`translate(${S.cam.x} ${S.cam.y}) scale(${S.cam.z})`);
    renderMinimap();
  }
  function changeCamera(nx,ny,nz,animate=false){
    nz=Math.max(.12,Math.min(2.5,nz));
    if(!animate||window.matchMedia('(prefers-reduced-motion: reduce)').matches){S.cam={x:nx,y:ny,z:nz};setCamera();return;}
    const from={...S.cam},to={x:nx,y:ny,z:nz};
    if(S.anim)cancelAnimationFrame(S.anim);
    const start=performance.now(),duration=420;
    const tick=(now)=>{
      const t=Math.min(1,(now-start)/duration),ease=1-Math.pow(1-t,3);
      S.cam={x:from.x+(to.x-from.x)*ease,y:from.y+(to.y-from.y)*ease,z:from.z+(to.z-from.z)*ease};
      setCamera();
      if(t<1)S.anim=requestAnimationFrame(tick);else S.anim=null;
    };
    S.anim=requestAnimationFrame(tick);
  }
  function cancelCameraAnim(){if(S.anim){cancelAnimationFrame(S.anim);S.anim=null;}}
  function fitGraph(animate=true){
    if(!S.norm)return;
    const v=viewport(),w=S.graph.width,h=S.graph.height;
    const z=Math.min(1.7,Math.max(.12,Math.min((v.w-46)/w,(v.h-48)/h)));
    changeCamera((v.w-w*z)/2,(v.h-h*z)/2,z,animate);
  }
  function focusState(id,animate=true){
    const node=S.norm?.byId.get(id);if(!node)return;
    const v=viewport();let z=S.graphMode==='network'?.95:1;
    if(v.w<590)z=.88;
    const cx=node.x+node.w/2,cy=node.y+node.h/2;
    changeCamera(v.w*.49-cx*z,v.h*.41-cy*z,z,animate);
  }
  function zoomBy(factor,screenX,screenY){
    const v=viewport(),sx=screenX??v.w/2,sy=screenY??v.h/2;
    const x=(sx-S.cam.x)/S.cam.z,y=(sy-S.cam.y)/S.cam.z;
    const z=Math.max(.12,Math.min(2.5,S.cam.z*factor));
    changeCamera(sx-x*z,sy-y*z,z,false);
  }
  function graphClientPoint(e){const r=$graph.getBoundingClientRect();return {x:e.clientX-r.left,y:e.clientY-r.top};}
  function graphPointerDown(e){
    if(!S.norm||S.view!=='map')return;
    const p=graphClientPoint(e);
    S.pointers.set(e.pointerId,p);
    if(S.pointers.size>=2){
      const pts=[...S.pointers.values()].slice(0,2);
      S.pinch={distance:Math.hypot(pts[1].x-pts[0].x,pts[1].y-pts[0].y)||1,z:S.cam.z,cx:(pts[0].x+pts[1].x)/2,cy:(pts[0].y+pts[1].y)/2,cam:{...S.cam}};
      S.pan=null;try{$graph.setPointerCapture(e.pointerId);}catch{};
      return;
    }
    if(e.target.closest?.('.node-group')||e.target.closest?.('.edge'))return;
    if(e.button!==0 && e.pointerType==='mouse')return;
    cancelCameraAnim();S.pan={pointerId:e.pointerId,x:p.x,y:p.y,startX:S.cam.x,startY:S.cam.y,moved:false};
    try{$graph.setPointerCapture(e.pointerId);}catch{};
    $graph.classList.add('panning');
  }
  function graphPointerMove(e){
    if(!S.pointers.has(e.pointerId))return;
    const p=graphClientPoint(e);S.pointers.set(e.pointerId,p);
    if(S.pointers.size>=2 && S.pinch){
      const pts=[...S.pointers.values()].slice(0,2);
      const dist=Math.max(1,Math.hypot(pts[1].x-pts[0].x,pts[1].y-pts[0].y));
      const mid={x:(pts[0].x+pts[1].x)/2,y:(pts[0].y+pts[1].y)/2};
      const z=Math.min(2.5,Math.max(.12,S.pinch.z*dist/S.pinch.distance));
      const wx=(S.pinch.cx-S.pinch.cam.x)/S.pinch.z,wy=(S.pinch.cy-S.pinch.cam.y)/S.pinch.z;
      changeCamera(mid.x-wx*z,mid.y-wy*z,z,false);
    }else if(S.pan&&S.pan.pointerId===e.pointerId){
      if(Math.abs(p.x-S.pan.x)+Math.abs(p.y-S.pan.y)>5)S.pan.moved=true;
      if(S.pan.moved)changeCamera(S.pan.startX+p.x-S.pan.x,S.pan.startY+p.y-S.pan.y,S.cam.z,false);
    }
  }
  function graphPointerUp(e){
    S.pointers.delete(e.pointerId);
    if(S.pan&&S.pan.pointerId===e.pointerId)S.pan=null;
    if(S.pointers.size<2)S.pinch=null;
    if(!S.pan)$graph.classList.remove('panning');
    try{if($graph.hasPointerCapture(e.pointerId))$graph.releasePointerCapture(e.pointerId);}catch{}
  }
  function showGraphTip(ev,title,desc){
    const tip=$('graphTooltip');
    tip.innerHTML=`<strong>${esc(truncate(title,120))}</strong><small>${esc(truncate(desc,200))}</small>`;
    tip.classList.remove('hidden');positionGraphTip(ev);
  }
  function positionGraphTip(ev){
    const el=$('graphContainer'),r=el.getBoundingClientRect(),tip=$('graphTooltip');
    let x=ev.clientX-r.left+14,y=ev.clientY-r.top+12;
    if(x+260>r.width)x=Math.max(9,x-282);
    if(y+90>r.height)y=Math.max(10,y-100);
    tip.style.left=x+'px';tip.style.top=y+'px';
  }
  function hideGraphTip(){$('graphTooltip').classList.add('hidden');}
  function renderMinimap(){
    if(!S.norm||S.view!=='map'||$('graphContainer').classList.contains('hidden'))return;
    const canvas=$mini,r=canvas.getBoundingClientRect(),w=Math.max(1,r.width),h=Math.max(1,r.height);
    const dpr=Math.min(2,window.devicePixelRatio||1);
    canvas.width=Math.floor(w*dpr);canvas.height=Math.floor(h*dpr);
    const ctx=canvas.getContext('2d');if(!ctx)return;
    ctx.scale(dpr,dpr);ctx.clearRect(0,0,w,h);
    const pad=8,scale=Math.min((w-pad*2)/S.graph.width,(h-pad*2)/S.graph.height);
    const offX=(w-S.graph.width*scale)/2,offY=(h-S.graph.height*scale)/2;
    const theme=getComputedStyle(root);
    if(S.graphMode==='stages'){
      ctx.fillStyle=theme.getPropertyValue('--border').trim();
      for(const p of S.graph.phasePositions){ctx.globalAlpha=.35;ctx.fillRect(offX+p.x*scale,offY+p.y*scale,p.w*scale,p.h*scale);}ctx.globalAlpha=1;
    }
    ctx.strokeStyle=theme.getPropertyValue('--faint').trim();ctx.lineWidth=.55;ctx.globalAlpha=.28;
    for(const e of S.graph.edges){const a=S.norm.byId.get(e.src),b=S.norm.byId.get(e.dst);if(!a||!b)continue;
      ctx.beginPath();ctx.moveTo(offX+(a.x+a.w/2)*scale,offY+(a.y+a.h/2)*scale);ctx.lineTo(offX+(b.x+b.w/2)*scale,offY+(b.y+b.h/2)*scale);ctx.stroke();}
    ctx.globalAlpha=1;
    for(const n of S.norm.nodes){ctx.fillStyle=n.id===S.selected?.id?theme.getPropertyValue('--cyan').trim():(kindColors[n.kind]||'var(--muted)').replace('var(--blue)',theme.getPropertyValue('--blue').trim()).replace('var(--cyan)',theme.getPropertyValue('--cyan').trim()).replace('var(--amber)',theme.getPropertyValue('--amber').trim()).replace('var(--green)',theme.getPropertyValue('--green').trim()).replace('var(--purple)',theme.getPropertyValue('--purple').trim());
      ctx.fillRect(offX+n.x*scale,offY+n.y*scale,Math.max(1.3,n.w*scale),Math.max(1.3,n.h*scale));}
    const v=viewport(),left=-S.cam.x/S.cam.z,top=-S.cam.y/S.cam.z;
    ctx.strokeStyle=theme.getPropertyValue('--cyan').trim();ctx.lineWidth=1.7;
    ctx.strokeRect(offX+left*scale,offY+top*scale,v.w/S.cam.z*scale,v.h/S.cam.z*scale);
    canvas._map={scale,offX,offY};
  }
  function minimapJump(ev){
    if(!S.norm||!$mini._map)return;
    const r=$mini.getBoundingClientRect();const mm=$mini._map;
    const wx=(ev.clientX-r.left-mm.offX)/mm.scale,wy=(ev.clientY-r.top-mm.offY)/mm.scale;
    const v=viewport();changeCamera(v.w/2-wx*S.cam.z,v.h/2-wy*S.cam.z,S.cam.z,true);
  }

  // -------------------------- Semantic library -------------------------------
  const libraryLabels={
    capabilities:'Capabilities',policies:'Policies',predicates:'Predicates',invariants:'Invariants',
    dependencies:'Dependencies',knowledge:'Knowledge',schemas:'Data schemas',signals:'Signals',
    operations:'Pure operations',sources:'Data providers',batches:'Parallel batches',extensions:'Extensions'
  };
  const libKey=(item,key)=>String(item?.[key]??'');
  function libraryItems(cat){
    if(cat==='extensions')return Object.entries(obj(S.raw.extensions)).map(([name,value])=>({name,value}));
    return S.norm.library[cat]||[];
  }
  function itemName(cat,it,i){
    if(cat==='capabilities')return it.alias||it.ref||'#'+i;
    if(cat==='policies')return it.ref||'#'+i;
    if(cat==='schemas')return it.id||'#'+i;
    if(cat==='signals')return it.id||'#'+i;
    if(cat==='sources')return it.provider||'#'+i;
    if(cat==='extensions')return it.name;
    if(cat==='batches')return it.id||'#'+i;
    if(cat==='operations')return it.ref||'#'+i;
    if(cat==='dependencies')return it.ref||'#'+i;
    return it.id||it.name||it.ref||'#'+i;
  }
  function itemSummary(cat,it){
    const ss={
      capabilities:it.ref,policies:it.statement,predicates:it.expression?JSON.stringify(it.expression):null,invariants:it.always?JSON.stringify(it.always):null,
      knowledge:it.text,dependencies:it.purpose||it.status,schemas:it.description||it.title||it.type,
      operations:it.notes,signals:it.payloadSchema,sources:arr(it.metrics).join(' · '),batches:it.dispatchSemantics,
      extensions:typeof it.value==='object'?JSON.stringify(it.value).slice(0,180):String(it.value)
    };
    return truncate(ss[cat]||it.description||it.notes||it.ref||'—',200);
  }
  function itemTag(cat,it){
    if(cat==='capabilities')return it.bindingStatus||it.effect||'capability';
    if(cat==='policies')return it.strength||'policy';
    if(cat==='dependencies')return it.status||'dependency';
    if(cat==='knowledge')return it.kind||'knowledge';
    if(cat==='sources')return it.group||'provider';
    if(cat==='schemas')return it.type||'schema';
    if(cat==='operations')return it.implementation||'operation';
    if(cat==='batches')return it.compilerStatus||'batch';
    return cat.slice(0,-1);
  }
  function renderLibrary(){
    const lib={...S.norm.library,extensions:libraryItems('extensions')};
    const categories=Object.keys(libraryLabels).filter(k=>libraryItems(k).length>0);
    if(!categories.includes(S.libCategory))S.libCategory=categories[0]||'capabilities';
    const items=libraryItems(S.libCategory);
    const query=S.libFilter.trim().toLowerCase();
    const matches=items.map((it,index)=>({it,index})).filter(({it})=>!query||JSON.stringify(it).toLowerCase().includes(query));
    const tabs=categories.map(key=>`<button class="subtab ${key===S.libCategory?'active':''}" data-action="category" data-id="${esc(key)}">${esc(libraryLabels[key])} <span class="num">${libraryItems(key).length}</span></button>`).join('');
    $('dataView').innerHTML=`<div class="content-heading"><div><div class="eyebrow">SEMANTIC CATALOG</div><h2>What the workflow means.</h2><p>Every capability, rule, calculation, schema and external dependency remains inspectable as a first-class definition.</p></div><label class="search-wrap" style="margin:0;width:min(260px,100%);flex:none"><span>⌕</span><input id="librarySearch" aria-label="Search semantic catalog" placeholder="Search definitions…" value="${esc(S.libFilter)}"></label></div><div class="subtabs">${tabs}</div><div class="filterline"><span class="pill">${matches.length} / ${items.length} shown</span><span class="muted fine">Select a card to open its exact FWIR declaration.</span></div><div class="grid-cards">${matches.map(({it,index})=>`<button class="data-card ${S.selected?.type===S.libCategory&&S.selected?.id===String(index)?'selected':''}" data-action="library" data-category="${esc(S.libCategory)}" data-id="${index}"><div class="card-top"><span class="pill ${/unimplemented|unresolved|not_provided|missing|requires/i.test(itemTag(S.libCategory,it))?'warn':''}">${esc(truncate(itemTag(S.libCategory,it),40))}</span><span class="faint mini mono">${pad(index+1)}</span></div><strong>${esc(itemName(S.libCategory,it,index))}</strong><p>${esc(itemSummary(S.libCategory,it))}</p><div class="card-foot"><span>${sourceRanges(it).length?'↗ Source-linked':'◦ Declared'}</span><span>Inspect ↗</span></div></button>`).join('')}</div>${matches.length?'':'<div class="nothing-found">No matching definitions in this category.</div>'}`;
  }

  // ------------------------------ Assurance view -----------------------------
  function issueSeverity(i){return String(i?.severity||'unclassified').toLowerCase();}
  function severityClass(s){return ['blocking','error','critical'].includes(s)?'bad':s==='warning'?'warn':'cyan';}
  function renderAudit(){
    const n=S.norm,blocking=n.issues.filter(i=>severityClass(issueSeverity(i))==='bad'),warnings=n.issues.filter(i=>issueSeverity(i)==='warning');
    const issueFilters=['all','blocking','warning'];
    const filtered=n.issues.map((it,index)=>({it,index})).filter(({it})=>S.issueFilter==='all'||(S.issueFilter==='blocking'?severityClass(issueSeverity(it))==='bad':issueSeverity(it)==='warning'));
    const eligibility=S.raw.validation?.releaseEligible===true;
    const deps=n.library.dependencies;
    $('dataView').innerHTML=`
      <div class="content-heading"><div><div class="eyebrow">RELEASE ASSURANCE</div><h2>Make uncertainty visible.</h2><p>These are the validation issues recorded in the uploaded FWIR—not findings invented by the viewer. Examine source gaps and implementation constraints before treating a draft as executable.</p></div><span class="pill ${eligibility?'good':'bad'}">${eligibility?'Release eligible':'Not release eligible'}</span></div>
      <div class="audit-summary"><div class="audit-tile"><strong style="color:var(--red)">${blocking.length}</strong><span>Blocking issues</span></div><div class="audit-tile"><strong style="color:var(--amber)">${warnings.length}</strong><span>Warnings</span></div><div class="audit-tile"><strong>${deps.length}</strong><span>Dependencies</span></div></div>
      <div class="sect-title"><span>Recorded specification issues</span><span>${n.issues.length} total</span></div>
      <div class="filterline">${issueFilters.map(f=>`<button class="subtab ${S.issueFilter===f?'active':''}" data-action="issue-filter" data-id="${f}">${nice(f)}</button>`).join('')}</div>
      <div class="issue-list">${filtered.map(({it,index})=>`<button class="issue-row ${S.selected?.type==='issue'&&Number(S.selected.id)===index?'selected':''}" data-action="issue" data-id="${index}"><span class="pill ${severityClass(issueSeverity(it))}">${esc(issueSeverity(it))}</span><span class="issue-code">${esc(it.code||'#'+(index+1))}</span><span><span class="issue-message">${esc(it.message||'No description')}</span><span class="issue-related">${esc([it.category,it.related].filter(Boolean).join(' · '))}</span></span><span class="issue-arrow">↗</span></button>`).join('')}</div>
      ${!filtered.length?'<div class="nothing-found">No issues in this filter.</div>':''}
      <div class="sect" style="margin-top:34px"><div class="sect-title"><span>Source & implementation dependencies</span><span>${deps.length}</span></div>
      ${deps.map((it,index)=>`<div class="dependency-row" data-action="library" data-category="dependencies" data-id="${index}" role="button" tabindex="0"><div><div class="dep-path">${esc(it.ref||it.id)}</div><div class="mini muted">${esc(truncate(it.purpose||it.kind||'',130))}</div></div><span class="pill ${it.status==='not_provided_with_upload'?'warn':''}">${esc(truncate(it.status||'unspecified',32))}</span></div>`).join('')}
      <div class="sect"><div class="sect-title">Validation metadata</div><div class="detail-box"><strong>${esc(S.raw.validation?.status||'unclassified')}</strong><small>${esc(S.raw.validation?.localCheckNote||'Validation details are recorded in the document.')}</small></div><button class="ui-btn" data-action="selection" data-category="workflow" data-id="root">Inspect full validation JSON ↗</button></div>`;
  }

  // ------------------------------ Source view --------------------------------
  function sectionCounts(section){
    const [a,b]=arr(section.lines),first=Number(a||0),last=Number(b||0);
    return S.norm.nodes.filter(n=>n.provenance.some(p=>Number(p.startLine||0)<=last&&Number(p.endLine||0)>=first)).length;
  }
  function renderSource(){
    const sections=arr(S.raw.provenance?.sourceCoverage);
    if(S.sourceSection===null&&sections.length)S.sourceSection=0;
    const selected=sections[S.sourceSection]||null;
    const declaredCount=Number(S.raw.source?.lineCount||0);
    const sourceCount=Number.isSafeInteger(declaredCount)&&declaredCount>0?declaredCount:0;
    const allProv=S.norm.nodes.flatMap(n=>n.provenance);
    const intervals=allProv.map(p=>[Math.max(1,Math.ceil(Number(p.startLine)||0)),Math.min(sourceCount,Math.floor(Number(p.endLine)||0))]).filter(([a,b])=>a<=b).sort((a,b)=>a[0]-b[0]);
    let coveredCount=0,lastEnd=0;
    for(const [a,b] of intervals){if(b>lastEnd){coveredCount+=b-Math.max(a,lastEnd+1)+1;lastEnd=b;}}
    const coverage=sourceCount?Math.round(100*coveredCount/sourceCount):0;
    const cards=sections.map((it,index)=>{const [a,b]=arr(it.lines),c=sectionCounts(it);return `<button class="coverage-item ${S.sourceSection===index?'selected':''}" data-action="source-section" data-id="${index}"><span class="coverage-bar"><span style="width:${Math.max(5,Math.min(100,c/Math.max(1,S.norm.nodes.length)*350))}%"></span></span><span class="main"><strong>${esc(it.section||'Section')}</strong><small>Lines ${esc(a)}–${esc(b)}</small></span><span class="pill">${c} states</span></button>`;}).join('');
    const first=Number(selected?.lines?.[0]||1),last=Number(selected?.lines?.[1]||sourceCount);
    let lineMarkup='';
    if(S.sourceLines.length){
      lineMarkup=S.sourceLines.map((line,i)=>{
        const num=i+1,inRange=num>=first&&num<=last;
        const m=line.match(/^\s{0,3}(#{1,6})\s/);
        return `<div class="source-line ${inRange?'in-scope':''} ${m?'heading':''}" id="source-line-${num}"><span class="num">${num}</span><span class="txt">${esc(line)}</span></div>`;
      }).join('');
    }
    const related=selected?S.norm.nodes.filter(n=>n.provenance.some(p=>Number(p.startLine||0)<=last&&Number(p.endLine||0)>=first)):[];
    $('dataView').innerHTML=`
      <div class="content-heading"><div><div class="eyebrow">SOURCE ↔ SPECIFICATION</div><h2>Trace every design decision.</h2><p>Navigate Markdown line spans and the states derived from them. Original text is shown only when you attach the source file; provenance references come directly from the JSON.</p></div><button class="ui-btn" data-action="load-source">＋ Attach source .md</button></div>
      <div class="filterline"><span class="pill">${sourceCount} source lines</span><span class="pill cyan">${coveredCount} lines referenced by state spans · ${coverage}%</span><span class="pill">${sections.length} sections</span></div>
      <div class="source-overlap-note">Coverage counts here reflect overlaps with <em>state</em> provenance spans, not a completeness judgment about the translated skill. Policy and knowledge provenance may reference additional lines.</div>
      <div class="coverage-layout"><div class="coverage-list">${cards||'<div class="nothing-found">No sourceCoverage entries found.</div>'}<div class="detail-box"><strong>${related.length} states overlap the selected section</strong><small>Click a state below to inspect its semantics.</small></div>${related.slice(0,70).map(n=>`<button class="state-row" data-action="state" data-id="${esc(n.id)}"><span class="node-mark"></span><span style="min-width:0"><span class="row-label">${esc(n.label)}</span><span class="row-foot">${esc(n.id)}</span></span></button>`).join('')}</div>
      <div class="source-sheet"><div class="source-sheet-head"><div><strong class="fine">${esc(S.sourceFilename||S.raw.source?.uploadedFilename||S.raw.source?.originalName||'Original SKILL.md')}</strong><div class="mini faint">${selected?esc(selected.section)+' · lines '+first+'–'+last:'Source revision '+esc(String(S.raw.source?.sha256||'').slice(0,14))}</div></div><span class="pill ${S.sourceLines.length?'good':'warn'}">${S.sourceLines.length?'Source attached':'Text not attached'}</span></div>${S.sourceLines.length?`<div class="source-lines" id="sourceLines">${lineMarkup}</div>`:`<div class="source-placeholder"><div class="eyebrow" style="margin-bottom:11px">SOURCE NOT ATTACHED</div>FWIR contains the source file name and exact line references, but not the original Markdown body.<br><br>Attach <strong>${esc(S.raw.source?.uploadedFilename||S.raw.source?.originalName||'the original SKILL.md')}</strong> using the button above to see highlighted source text here. The file remains on your device.<br><br><button class="ui-btn" data-action="load-source" style="margin-top:15px">Attach source file</button></div>`}</div></div>`;
    if(S.sourceLines.length){requestAnimationFrame(()=>$('source-line-'+first)?.scrollIntoView({block:'start'}));}
  }
  function renderDataView(){
    if(!S.norm)return;
    if(S.view==='library')renderLibrary();
    else if(S.view==='audit')renderAudit();
    else if(S.view==='source')renderSource();
  }

  // ------------------------------- Inspector ---------------------------------
  function provenanceHtml(p){
    const ps=sourceRanges(p);
    if(!ps.length)return '<div class="detail-box"><small>No direct source provenance is declared on this item.</small></div>';
    return ps.map((x,i)=>{
      const line=Number(x.startLine||0),end=Number(x.endLine||line);
      return `<div class="source-link"><div class="mini mono">${esc(x.path||S.raw.source?.uploadedFilename||'Source')} · L${line}${end>line?'–'+end:''}</div><div class="mini muted">${esc(nice(x.derivation||'unspecified'))} · ${esc(String(x.sourceRevision||'').slice(0,23))}…</div>${line?`<button data-action="source-line" data-line="${line}">↗ View source context</button>`:''}</div>`;
    }).join('');
  }
  function rawHtml(item){
    const json=pretty(item);
    // Full selected definition is available via the copy button, even when preview is truncated.
    const limit=35000;
    return `<details class="sect"><summary class="sect-title" style="cursor:pointer">Raw definition <span class="mini">${fmtNum(json.length)} chars · expand</span></summary><pre class="pre-json">${esc(json.length>limit?json.slice(0,limit)+'\n\n… [preview truncated; use Copy to get full JSON]':json)}</pre></details>`;
  }
  function sect(title,body,side=''){return `<section class="sect"><div class="sect-title"><span>${esc(title)}</span>${side?`<span>${esc(side)}</span>`:''}</div>${body}</section>`;}
  function keyVals(fields){
    return `<dl class="kv">${fields.filter(x=>!blankish(x[1])).map(([k,v])=>`<dt>${esc(k)}</dt><dd>${esc(typeof v==='object'?truncate(JSON.stringify(v),250):v)}</dd>`).join('')}</dl>`;
  }
  function clickableState(id,label,foot=''){
    const exists=S.norm.byId.has(id);
    if(!exists)return `<div class="detail-box"><strong>${esc(label||id)}</strong><small>Unknown state: ${esc(id)}</small></div>`;
    return `<div class="detail-box click-box" role="button" tabindex="0" data-action="state" data-id="${esc(id)}"><strong>${esc(label||S.norm.byId.get(id).label)} <span class="accent">↗</span></strong><small>${esc(foot||id)}</small></div>`;
  }
  function findIssuesFor(item){
    const ps=sourceRanges(item);
    return S.norm.issues.map((v,index)=>({v,index})).filter(({v})=>{
      if(!ps.length)return false;
      const vs=sourceRanges(v);
      return ps.some(a=>vs.some(b=>a.path===b.path&&Number(a.startLine||0)<=Number(b.endLine||0)&&Number(a.endLine||0)>=Number(b.startLine||0)));
    });
  }
  function relatedIssuesHtml(item){
    const issues=findIssuesFor(item);
    if(!issues.length)return '';
    return sect('Overlapping recorded issues',issues.slice(0,9).map(({v,index})=>`<div class="detail-box click-box" data-action="issue" data-id="${index}" role="button" tabindex="0"><span class="pill ${severityClass(issueSeverity(v))}">${esc(v.severity)}</span><strong style="margin-top:6px">${esc(v.code||'#'+(index+1))}</strong><small>${esc(truncate(v.message,180))}</small></div>`).join(''),issues.length+' total');
  }
  function stateInspector(id){
    const n=S.norm.byId.get(id);if(!n)return '';
    const b=n.body,cap=S.norm.library.capabilities.findIndex(c=>c.alias===b.use),
      op=S.norm.library.operations.findIndex(c=>c.ref===b.operation);
    let body=`<div class="inspector-id">${esc(n.id)}</div><h2 class="inspector-title">${esc(n.label)}</h2><div class="inspector-tags"><span class="pill cyan">${esc(n.kind)}</span><span class="pill">${esc(phaseLabel(n.phase))}</span><span class="pill">${n.cases.length} cases</span><span class="pill">${n.routes.length} routes</span></div>`;
    const basics=[['Activity type',n.kind],['Capability alias',b.use],['Pure operation',b.operation],['Approval policy',b.policy],['Fan-out batch',b.batchRef],['Terminal outcome',b.outcome],['Compiler status',b.compilerStatus],['Failure handling',b.failureSemantics]];
    body+=sect('Activity definition',keyVals(basics)+((cap>=0)?`<div class="detail-box click-box" role="button" tabindex="0" data-action="library" data-category="capabilities" data-id="${cap}"><strong>↗ ${esc(S.norm.library.capabilities[cap].ref)}</strong><small>Registered capability candidate · ${esc(S.norm.library.capabilities[cap].bindingStatus||'unknown status')}</small></div>`:'')+((op>=0)?`<div class="detail-box click-box" role="button" tabindex="0" data-action="library" data-category="operations" data-id="${op}"><strong>↗ ${esc(b.operation)}</strong><small>Deterministic operation definition</small></div>`:'')+((b.batchRef)?(()=>{const ix=S.norm.library.batches.findIndex(v=>v.id===b.batchRef);return ix>=0?`<div class="detail-box click-box" role="button" tabindex="0" data-action="library" data-category="batches" data-id="${ix}"><strong>↗ Parallel batch: ${esc(b.batchRef)}</strong><small>Inspect all-settled fan-out and aggregation semantics.</small></div>`:''})():'')+((b.outputBinding)?`<div class="detail-box"><strong>Output binding</strong><small class="mono">${esc(JSON.stringify(b.outputBinding))}</small></div>`:''));
    if(n.cases.length){
      const caseMap=new Map(n.cases.map(c=>[c.handoff,c]));
      body+=sect('Outgoing cases & transitions',n.routes.map((r,i)=>{
        const c=caseMap.get(r.on)||{},target=r.control?.target||r.target||{},dest=String(target.state||target.kind||'?');
        return `<div class="route-item"><button data-action="state" data-id="${esc(dest)}"><span><strong>${esc(c.on||'Unmapped event')} <span class="faint">→</span> ${esc(r.on||'handoff')}</strong><small>${esc(dest)}${c.guard?' · guard '+esc(c.guard):''}</small></span><span class="route-arrow">↗</span></button></div>`;
      }).join(''),n.routes.length+' routes');
    }
    if(n.inputs.length)body+=sect('Inbound references',Array.from(new Set(n.inputs)).slice(0,20).map(src=>clickableState(src,null,'Incoming route')).join(''),String(new Set(n.inputs).size));
    if(arr(n.raw.assertions).length)body+=sect('Assertions',`<div class="detail-box"><small>${esc(pretty(n.raw.assertions))}</small></div>`);
    body+=sect('Source provenance',provenanceHtml(n.raw));
    body+=relatedIssuesHtml(n.raw);
    body+=rawHtml(n.raw);
    return body;
  }
  function libraryInspector(cat,index){
    const it=libraryItems(cat)[Number(index)];if(!it)return '';
    const name=itemName(cat,it,index);
    let html=`<div class="inspector-id">${esc(cat+' / '+(Number(index)+1))}</div><h2 class="inspector-title">${esc(name)}</h2><div class="inspector-tags"><span class="pill cyan">${esc(libraryLabels[cat]||cat)}</span><span class="pill ${/unresolved|unimplemented|not_provided/i.test(itemTag(cat,it))?'warn':''}">${esc(itemTag(cat,it))}</span></div>`;
    const summary=itemSummary(cat,it);
    html+=sect('Meaning',`<div class="quote">${esc(summary)}</div>`);
    const fields=Object.entries(it).filter(([k,v])=>!['provenance','expression','always','notes','text','statement','value','metrics'].includes(k) && (typeof v!=='object'||v===null)).slice(0,17);
    html+=sect('Declared properties',keyVals(fields.map(([k,v])=>[nice(k),v])));
    if(cat==='sources'&&it.metrics)html+=sect('Metrics',it.metrics.map(m=>`<span class="pill" style="margin:2px">${esc(m)}</span>`).join(''));
    if(cat==='batches')html+=sect('Batch semantics',`<div class="detail-box"><strong>${esc(it.dispatchSemantics||'Dynamic batch')}</strong><small>${esc(JSON.stringify(it.join||{}))}</small></div>`);
    if(cat==='extensions')html+=sect('Extension value',`<pre class="pre-json">${esc(truncate(pretty(it.value),16000))}</pre>`);
    const related=[];
    for(const n of S.norm.nodes){
      const s=JSON.stringify(n.raw);
      if(cat==='capabilities'&&n.body.use===it.alias)related.push(n);
      else if(cat==='operations'&&n.body.operation===it.ref)related.push(n);
      else if(cat==='batches'&&n.body.batchRef===it.id)related.push(n);
      else if(cat==='policies'&&n.body.policy===it.ref)related.push(n);
      else if(cat==='predicates'&&it.id&&s.includes('"'+it.id+'"'))related.push(n);
    }
    if(related.length)html+=sect('Used by workflow states',related.map(n=>clickableState(n.id)).join(''),related.length+' uses');
    html+=sect('Source provenance',provenanceHtml(it));
    html+=relatedIssuesHtml(it);
    html+=rawHtml(it);
    return html;
  }
  function issueInspector(id){
    const it=S.norm.issues[Number(id)];if(!it)return '';
    const type=issueSeverity(it),title=it.code||'Issue #'+(Number(id)+1);
    let html=`<div class="inspector-id">${esc(it.category||'Recorded validation issue')}</div><h2 class="inspector-title">${esc(title)}</h2><div class="inspector-tags"><span class="pill ${severityClass(type)}">${esc(type)}</span><span class="pill">Recorded finding</span></div>`;
    html+=sect('Finding',`<div class="quote">${esc(it.message||'No description')}</div>`);
    html+=sect('References',keyVals([['Category',it.category],['Related item',it.related],['Source',sourceRanges(it).map(v=>v.path).join(', ')]]));
    if(it.related){
      for(const cat of ['dependencies','capabilities','policies','operations']){
        const ix=libraryItems(cat).findIndex(v=>(v.ref||v.id||v.alias)===it.related);
        if(ix>=0)html+=`<div class="detail-box click-box" data-action="library" data-category="${cat}" data-id="${ix}" role="button" tabindex="0"><strong>↗ ${esc(it.related)}</strong><small>Inspect related ${cat.slice(0,-1)} definition</small></div>`;
      }
    }
    html+=sect('Source provenance',provenanceHtml(it));
    html+=rawHtml(it);
    return html;
  }
  function edgeInspector(id){
    const it=S.graph.edges.find(e=>e.key===id);if(!it)return '';
    let html=`<div class="inspector-id">DECLARED TRANSITIONS</div><h2 class="inspector-title">${esc(S.norm.byId.get(it.src)?.label||it.src)} → ${esc(S.norm.byId.get(it.dst)?.label||it.dst)}</h2><div class="inspector-tags"><span class="pill cyan">${it.routes.length} route${it.routes.length===1?'':'s'}</span></div>`;
    html+=sect('From',clickableState(it.src));html+=sect('To',clickableState(it.dst));
    html+=sect('Handoff decisions',it.handoffs.map((h,i)=>`<div class="detail-box"><strong>${esc(h)}</strong><small>${esc(S.norm.byId.get(it.src)?.cases.find(c=>c.handoff===h)?.on||'No matching declared event')}</small></div>`).join(''));
    html+=rawHtml({from:it.src,to:it.dst,handoffs:it.handoffs,routes:it.routes});return html;
  }
  function sourceSectionInspector(id){
    const item=arr(S.raw.provenance?.sourceCoverage)[Number(id)];if(!item)return '';
    const [a,b]=arr(item.lines);const related=S.norm.nodes.filter(n=>n.provenance.some(p=>Number(p.startLine||0)<=b&&Number(p.endLine||0)>=a));
    let html=`<div class="inspector-id">SOURCE COVERAGE</div><h2 class="inspector-title">${esc(item.section||'Section')}</h2><div class="inspector-tags"><span class="pill cyan">Lines ${esc(a)}–${esc(b)}</span><span class="pill">${related.length} states</span></div>`;
    html+=sect('Related states',related.map(n=>clickableState(n.id)).join('')||'<div class="detail-box">No state provenance overlaps this section.</div>');
    html+=rawHtml(item);return html;
  }
  function workflowInspector(){
    const raw=S.raw;
    let html=`<div class="inspector-id">${esc(raw.identity?.name||'Workflow')}</div><h2 class="inspector-title">${esc(S.norm.title)}</h2><div class="inspector-tags"><span class="pill cyan">${esc(raw.schema)}</span><span class="pill warn">${esc(raw.representationStatus||'unknown')}</span></div>`;
    html+=sect('Definition',keyVals([['Workflow version',raw.identity?.version],['Source',raw.source?.uploadedFilename],['Source lines',raw.source?.lineCount],['SHA-256',raw.source?.sha256],['Release eligible',raw.validation?.releaseEligible?'Yes':'No']]));
    html+=sect('Data contract',keyVals([['Input',raw.contract?.inputSchema],['Context',raw.contract?.contextSchema],['Output',raw.contract?.outputSchema],['Signals',arr(raw.contract?.signalSchemas).length],['Terminal outcomes',arr(raw.contract?.outcomes).length]]));
    html+=sect('Execution budget',keyVals(Object.entries(obj(raw.budget)).map(([k,v])=>[nice(k),typeof v==='object'?JSON.stringify(v):v])));
    html+=sect('Recorded validation',`<div class="detail-box"><strong>${esc(raw.validation?.status||'Unclassified')}</strong><small>${S.norm.issues.length} issues · ${S.norm.library.dependencies.length} dependencies · ${S.norm.edges.length} explicit transitions.</small></div><button class="ui-btn" data-action="view" data-id="audit">Open assurance review ↗</button>`);
    html+=sect('Source provenance',provenanceHtml(raw.provenance?.definitionSource));
    html+=rawHtml({identity:raw.identity,source:raw.source,contract:raw.contract,budget:raw.budget,validation:raw.validation,metadata:raw.metadata});
    return html;
  }
  function renderInspector(){
    const target=$('inspectorBody');
    if(!S.norm||!S.selected){target.innerHTML='<div class="empty-detail"><div class="orbit-icon">✧</div><strong style="color:var(--text)">Nothing selected</strong><span>Choose a state, route, semantic definition, validation issue, or source section.</span></div>';return;}
    const {type,id}=S.selected;
    let html='';
    if(type==='state')html=stateInspector(id);
    else if(type==='issue')html=issueInspector(id);
    else if(type==='edge')html=edgeInspector(id);
    else if(type==='workflow')html=workflowInspector();
    else if(type==='sourceSection')html=sourceSectionInspector(id);
    else html=libraryInspector(type,id);
    target.innerHTML=html;
    target.scrollTop=0;
  }
  function copySelection(){
    if(!S.selected){toast('Select an item before copying.');return;}
    let item=resolve(S.selected.type,S.selected.id);
    if(S.selected.type==='state')item=S.norm.byId.get(S.selected.id)?.raw;
    if(S.selected.type==='edge'){item={src:item?.src,dst:item?.dst,handoffs:item?.handoffs,routes:item?.routes};}
    const str=pretty(item||{});
    if(navigator.clipboard?.writeText){navigator.clipboard.writeText(str).then(()=>toast('Selected definition copied as JSON')).catch(()=>fallbackCopy(str));}
    else fallbackCopy(str);
  }
  function fallbackCopy(text){
    const t=document.createElement('textarea');t.value=text;t.style.position='fixed';t.style.left='-9999px';document.body.append(t);t.select();
    try{document.execCommand('copy');toast('Definition copied as JSON');}catch{toast('Copy unavailable; expand Raw definition and select text.');}t.remove();
  }

  // --------------------------- Structural trace ------------------------------
  S.trace={active:false,path:[],edges:[]};
  function startTrace(){
    if(!S.norm)return;
    const id=S.norm.byId.has(S.norm.initial)?S.norm.initial:S.norm.nodes[0]?.id;
    if(!id)return;
    S.trace={active:true,path:[id],edges:[]};
    $('tracePanel').classList.remove('hidden');$('btnTrace').classList.add('primary');
    select('state',id,{focus:true,showInspector:false});renderTrace();updateGraphSelection();
  }
  function stopTrace(){
    S.trace={active:false,path:[],edges:[]};$('tracePanel').classList.add('hidden');$('btnTrace').classList.remove('primary');updateGraphSelection();
  }
  function renderTrace(){
    if(!S.trace.active||!S.norm)return;
    const current=S.trace.path.at(-1),n=S.norm.byId.get(current);
    $('traceSteps').innerHTML=S.trace.path.map((id,i)=>`${i?'<span class="trace-sep">→</span>':''}<button data-action="trace-back" data-id="${i}" title="${esc(id)}">${esc(truncate(S.norm.byId.get(id)?.label||id,19))}</button>`).join('');
    if(!n){$('traceOptions').innerHTML='<span class="help">Unresolved state.</span>';return;}
    const options=n.routes;
    $('traceOptions').innerHTML=options.length?options.map((r,i)=>{
      const target=r.control?.target||r.target||{},d=String(target.state||target.kind||'—');
      const sig=n.cases.find(c=>c.handoff===r.on)?.on;
      return `<button data-action="trace-next" data-id="${i}" title="${esc(sig||r.on)}"><strong>${esc(truncate(sig||r.on,38))}</strong>${esc(truncate(S.norm.byId.get(d)?.label||d,32))} ↗</button>`;
    }).join(''):'<span class="help">No outgoing routes. This branch terminates here.</span>';
    $('traceSteps').scrollLeft=$('traceSteps').scrollWidth;
  }
  function traceNext(i){
    if(!S.trace.active||S.trace.path.length>=150)return;
    const src=S.trace.path.at(-1),state=S.norm.byId.get(src),r=state?.routes[Number(i)];if(!r)return;
    const target=r.control?.target||r.target||{},dst=String(target.state||'');
    if(!S.norm.byId.has(dst)){toast('Selected route has no valid target state.');return;}
    S.trace.path.push(dst);S.trace.edges.push(src+'\u0001'+dst);
    select('state',dst,{focus:true,showInspector:false});renderTrace();updateGraphSelection();
  }
  function traceBack(i){
    const index=Number(i);if(!S.trace.active||index<0||index>=S.trace.path.length)return;
    S.trace.path=S.trace.path.slice(0,index+1);S.trace.edges=S.trace.edges.slice(0,index);
    select('state',S.trace.path.at(-1),{focus:true,showInspector:false});renderTrace();updateGraphSelection();
  }
  const oldUpdateGraphSelection=updateGraphSelection;
  updateGraphSelection=function(){
    oldUpdateGraphSelection();
    if(!S.norm||S.view!=='map')return;
    const tr=S.trace.active?new Set(S.trace.path):new Set();
    const trEdges=S.trace.active?new Set(S.trace.edges):new Set();
    for(const n of S.norm.nodes)n.el?.classList.toggle('in-trace',tr.has(n.id));
    for(const e of S.graph.edges)e.el?.classList.toggle('path-highlight',trEdges.has(e.key));
  };

  // --------------------------- Source hash checking --------------------------
  S.sourceHashStatus='no_source';
  // Compact SHA-256 fallback allows provenance verification even in browser
  // contexts where Web Crypto is unavailable (e.g. certain local-file modes).
  function sha256Fallback(bytes){
    const K=[
      0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
      0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
      0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
      0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
      0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
      0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
      0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
      0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
    ];
    const H=new Uint32Array([0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19]);
    const total=Math.ceil((bytes.length+9)/64)*64;
    const block=new Uint8Array(total);block.set(bytes);block[bytes.length]=0x80;
    const bits=bytes.length*8,view=new DataView(block.buffer);
    view.setUint32(total-8,Math.floor(bits/0x100000000),false);
    view.setUint32(total-4,bits>>>0,false);
    const W=new Uint32Array(64),rotr=(x,n)=>(x>>>n)|(x<<(32-n));
    for(let start=0;start<total;start+=64){
      for(let i=0;i<16;i++)W[i]=view.getUint32(start+i*4,false);
      for(let i=16;i<64;i++){
        const x=W[i-15],y=W[i-2];
        const s0=rotr(x,7)^rotr(x,18)^(x>>>3),s1=rotr(y,17)^rotr(y,19)^(y>>>10);
        W[i]=(W[i-16]+s0+W[i-7]+s1)>>>0;
      }
      let [a,b,c,d,e,f,g,h]=H;
      for(let i=0;i<64;i++){
        const s1=rotr(e,6)^rotr(e,11)^rotr(e,25),ch=(e&f)^((~e)&g);
        const t1=(h+s1+ch+K[i]+W[i])>>>0;
        const s0=rotr(a,2)^rotr(a,13)^rotr(a,22),maj=(a&b)^(a&c)^(b&c);
        const t2=(s0+maj)>>>0;
        h=g;g=f;f=e;e=(d+t1)>>>0;d=c;c=b;b=a;a=(t1+t2)>>>0;
      }
      for(const [i,v] of [a,b,c,d,e,f,g,h].entries())H[i]=(H[i]+v)>>>0;
    }
    return Array.from(H,x=>x.toString(16).padStart(8,'0')).join('');
  }
  async function sourceHashCheck(bytes, documentAtStart, sourceAtStart){
    const expected=String(S.raw?.source?.sha256||'').replace(/^sha256:/,'').trim().toLowerCase();
    if(!expected||!/^[a-f0-9]{64}$/.test(expected)){S.sourceHashStatus='unverified';return;}
    try{

      let hex;
      if(globalThis.crypto?.subtle){
        const sum=await crypto.subtle.digest('SHA-256',bytes);
        hex=Array.from(new Uint8Array(sum),b=>b.toString(16).padStart(2,'0')).join('');
      }else hex=sha256Fallback(bytes);
      if(S.raw===documentAtStart && S.sourceFilename===sourceAtStart) S.sourceHashStatus=hex===expected?'match':'mismatch';
    }catch{S.sourceHashStatus='unverified';}
  }
  const loadedOriginal=loadFile;
  loadFile=async function(file){
    if(!file)return;
    if(fileType(file)==='json'){await loadedOriginal(file);}
    else if(fileType(file)==='md'){
      if(file.size>25*1024*1024){toast('File exceeds 25 MB.');return;}
      const bytes=new Uint8Array(await file.arrayBuffer());await loadedOriginal(file);
      if(S.norm){await sourceHashCheck(bytes,S.raw,S.sourceFilename);if(S.view==='source')renderSource();
        if(S.sourceHashStatus==='mismatch')toast('Warning: attached source SHA-256 differs from FWIR source revision.');
      }
    }else await loadedOriginal(file);
  };
  const loadOne=loadFile;
  let importQueue=Promise.resolve();
  loadFile=function(file){importQueue=importQueue.then(()=>loadOne(file)).catch(e=>toast('Could not open file: '+String(e.message||e)));return importQueue;};
  const oldRenderSource=renderSource;
  renderSource=function(){
    oldRenderSource();
    if(!S.norm||!S.sourceLines.length)return;
    const sheet=$('dataView').querySelector('.source-sheet-head');if(!sheet)return;
    const badge=sheet.querySelector('.pill');
    const verdict={match:'SHA-256 verified',mismatch:'SOURCE HASH MISMATCH',unverified:'Hash not verified',no_source:'No source attached'}[S.sourceHashStatus];
    if(badge){badge.textContent=verdict;badge.className='pill '+(S.sourceHashStatus==='match'?'good':S.sourceHashStatus==='mismatch'?'bad':'warn');}
    if(S.sourceHashStatus==='mismatch'){
      const warning=document.createElement('div');warning.className='source-placeholder';warning.style.cssText='padding:12px 16px;background:color-mix(in srgb,var(--red) 10%,transparent);color:var(--red);font-size:11px';
      warning.textContent='The attached source content does not match the source SHA-256 recorded in this FWIR. Line-number mappings below may be incorrect; do not treat them as verified provenance.';
      sheet.after(warning);
    }
  };

  // ------------------------------- Controls ----------------------------------
  function bind(){
    $('btnOpen').addEventListener('click',()=>$('jsonInput').click());
    $('btnOpenEmpty').addEventListener('click',()=>$('jsonInput').click());
    $('btnSource').addEventListener('click',()=>$('markdownInput').click());
    $('jsonInput').addEventListener('change',e=>{loadFile(e.target.files?.[0]);e.target.value='';});
    $('markdownInput').addEventListener('change',e=>{loadFile(e.target.files?.[0]);e.target.value='';});
    $('btnTheme').addEventListener('click',()=>{
      const next=root.dataset.theme==='dark'?'light':'dark';root.dataset.theme=next;
      try{localStorage.setItem('fwir-atlas-theme',next);}catch{}
      renderMinimap();
    });
    $('btnLeft').addEventListener('click',()=>{$('leftPanel').classList.toggle('open');$('rightPanel').classList.remove('open');});
    $('btnInspector').addEventListener('click',()=>{$('rightPanel').classList.toggle('open');$('leftPanel').classList.remove('open');});
    $('btnCloseInspector').addEventListener('click',()=>$('rightPanel').classList.remove('open'));
    $('btnCopySelection').addEventListener('click',copySelection);
    $('stateSearch').addEventListener('input',e=>{S.filter=e.target.value;renderStateList();});
    $('filterAll').addEventListener('click',()=>{S.onlyControl=false;$('filterAll').classList.add('active');$('filterCritical').classList.remove('active');renderStateList();});
    $('filterCritical').addEventListener('click',()=>{S.onlyControl=true;$('filterAll').classList.remove('active');$('filterCritical').classList.add('active');renderStateList();});
    qsa('.view-tab').forEach(b=>b.addEventListener('click',()=>switchView(b.dataset.view)));
    $('modeStages').addEventListener('click',()=>setGraphMode('stages'));
    $('modeNetwork').addEventListener('click',()=>setGraphMode('network'));
    $('btnFit').addEventListener('click',()=>fitGraph(true));
    $('btnFocus').addEventListener('click',()=>{if(S.selected?.type==='state')focusState(S.selected.id,true);else fitGraph(true);});
    $('btnPlus').addEventListener('click',()=>zoomBy(1.27));
    $('btnMinus').addEventListener('click',()=>zoomBy(.79));
    $('btnTrace').addEventListener('click',()=>S.trace.active?stopTrace():startTrace());
    $('btnTraceClose').addEventListener('click',stopTrace);
    $('btnTraceReset').addEventListener('click',startTrace);
    $graph.addEventListener('pointerdown',graphPointerDown);
    $graph.addEventListener('pointermove',graphPointerMove);
    $graph.addEventListener('pointerup',graphPointerUp);
    $graph.addEventListener('pointercancel',graphPointerUp);
    $graph.addEventListener('wheel',e=>{if(!S.norm)return;e.preventDefault();const p=graphClientPoint(e);zoomBy(Math.exp(-e.deltaY*(e.deltaMode===1?.032:.0015)),p.x,p.y);},{passive:false});
    $mini.addEventListener('click',minimapJump);
    listen(root,'click',onDelegatedClick);
    listen(root,'keydown',onDelegatedKeyboard);
    $('dataView').addEventListener('input',e=>{
      if(e.target.id==='librarySearch'){
        S.libFilter=e.target.value;const pos=e.target.selectionStart;
        renderLibrary();const search=$('librarySearch');search?.focus();if(search&&pos!==null)search.setSelectionRange(Math.min(pos,search.value.length),Math.min(pos,search.value.length));
      }
    });
    const review=$('atlas-server-review');
    listen($('btnServerReview'),'click',()=>{review.hidden=false;(review.querySelector('.atlas-catalog input[type=text]') || $('atlas-review-json')).focus();});
    // The server owns the catalog result; only an explicit click loads it into the graph.
    listen(root,'click',async e=>{
      const btn=e.target.closest?.('[data-atlas-load-revision]');
      if(!btn || !review.contains(btn))return;
      const el=$('atlas-catalog-document');
      if(!el || !el.value)return;
      const rev=btn.dataset.atlasLoadRevision;
      if(!/^[0-9a-f-]{36}$/i.test(rev))return;
      try{
        normalize(JSON.parse(el.value));
        const file=new File([el.value],`catalog-${rev}.json`,{type:'application/json'});
        await loadFile(file);
        if(S.jsonFilename===file.name){review.hidden=true; $('statusMessage').textContent='Shared catalog revision · inspected locally';}
      }catch(err){toast('Could not load stored revision: '+String(err.message||err));}
    });
    listen(review,'submit',e=>{if(e.target.matches('.atlas-catalog-form'))e.preventDefault();});
    listen($('atlas-review-close'),'click',()=>{review.hidden=true;$('btnServerReview').focus();});
    listen($('atlas-review-use-local'),'click',()=>{
      if(!S.raw){toast('Import a workflow first, or paste JSON into the review form.');return;}
      const text=S.rawText;
      if(text.length>262144){toast('Document exceeds the optional server review limit of 256 Ki characters.');return;}
      $('atlas-review-json').value=text;
      $('atlas-review-json').focus();
    });
    listen($('atlas-review-clear'),'click',()=>{ $('atlas-review-json').value=''; });
    // HTMX owns transmission; prevent native navigation if the connector is not active.
    listen($('atlas-review-form'),'submit',e=>e.preventDefault());
    initDrop();
    listen(window,'resize',()=>{renderMinimap();});
    try{const t=localStorage.getItem('fwir-atlas-theme');if(t==='light'||t==='dark')root.dataset.theme=t;}catch{}
  }
  function setGraphMode(mode){
    if(!S.norm||!S.norm.nodes.length||mode===S.graphMode)return;
    if(mode==='network' && S.norm.nodes.length>350){toast('Network layout is limited to 350 states; use Stages.');return;}
    S.graphMode=mode;
    $('modeStages').classList.toggle('active',mode==='stages');$('modeNetwork').classList.toggle('active',mode==='network');
    $('graphModeTitle').textContent=mode==='stages'?'Sequential structure':'Relationship topology';
    $('graphModeNote').textContent=mode==='stages'?'Drag to pan · arrows aggregate identical endpoints':'Force layout shows cross-stage connectivity';
    drawGraph(false);
    if(S.selected?.type==='state')focusState(S.selected.id,true);else fitGraph(true);
  }
  function onDelegatedClick(e){
    const el=e.target.closest?.('[data-action]');if(!el||!root.contains(el)||el.closest('#atlas-server-review'))return;
    const action=el.dataset.action,id=el.dataset.id;
    if(action==='state'){select('state',id,{view:'map'});}
    else if(action==='library'){S.libCategory=el.dataset.category;select(S.libCategory,String(id),{showInspector:true});}
    else if(action==='issue'){select('issue',String(id),{showInspector:true});}
    else if(action==='category'){S.libCategory=id;S.libFilter='';renderLibrary();}
    else if(action==='issue-filter'){S.issueFilter=id;renderAudit();}
    else if(action==='source-section'){S.sourceSection=Number(id);select('sourceSection',String(id),{showInspector:true});renderSource();}
    else if(action==='source-line'){gotoSource({startLine:Number(el.dataset.line)});}
    else if(action==='load-source')$('markdownInput').click();
    else if(action==='view')switchView(id);
    else if(action==='selection')select(el.dataset.category,id,{showInspector:true});
    else if(action==='trace-next')traceNext(id);
    else if(action==='trace-back')traceBack(id);
  }
  function onDelegatedKeyboard(e){
    if((e.key==='Enter'||e.key===' ')&&e.target.closest?.('[role="button"][data-action]')&&e.target.tagName!=='BUTTON'){
      e.preventDefault();e.target.closest('[role="button"][data-action]').click();return;
    }
    const editing=/^(INPUT|TEXTAREA|SELECT)$/.test(e.target?.tagName||'')||e.target?.isContentEditable;
    if(e.key==='Escape'&&!$('atlas-server-review').hidden){$('atlas-server-review').hidden=true;return;}
    if(e.target?.closest?.('#atlas-server-review'))return;
    if(e.key==='Escape'){
      if($('leftPanel').classList.contains('open')||$('rightPanel').classList.contains('open'))closeMobile();
      else if(S.trace.active)stopTrace();
      else if(editing)e.target.blur();return;
    }
    if((e.key==='/'||(e.key.toLowerCase()==='k'&&(e.metaKey||e.ctrlKey)))&&!editing){
      e.preventDefault();if(S.view==='library'){const s=$('librarySearch');s?.focus();}else $('stateSearch').focus();return;
    }
    if(editing)return;
    if(e.key.toLowerCase()==='f'&&S.view==='map'&&S.norm){e.preventDefault();fitGraph(true);}
    if(e.key.toLowerCase()==='t'&&S.view==='map'&&S.norm){e.preventDefault();S.trace.active?stopTrace():startTrace();}
    if(e.key==='ArrowRight'&&S.selected?.type==='state'&&S.view==='map'){
      const n=S.norm.byId.get(S.selected.id),id=n?.outputs.find(x=>S.norm.byId.has(x));if(id){e.preventDefault();select('state',id,{focus:true});}
    }
    if(e.key==='ArrowLeft'&&S.selected?.type==='state'&&S.view==='map'){
      const n=S.norm.byId.get(S.selected.id),id=n?.inputs.find(x=>S.norm.byId.has(x));if(id){e.preventDefault();select('state',id,{focus:true});}
    }
  }
  bind();
  return () => { lifecycle.abort(); cancelCameraAnim(); clearTimeout(S.toastTimer); };
}

// Stable application root: neither server review nor help swaps this element.
let mountedRoot=null, dispose=null;
function mount(){
  const root=document.getElementById('fwir-atlas');
  if(root===mountedRoot)return;
  dispose?.(); mountedRoot=root; dispose=root?bindAtlas(root):null;
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',mount,{once:true});
else mount();
// Shared EasyWordy runtime may replace the application shell on navigation.
const observer=new MutationObserver(()=>{if(!mountedRoot?.isConnected || document.getElementById('fwir-atlas')!==mountedRoot)mount();});
observer.observe(document.documentElement,{childList:true,subtree:true});
