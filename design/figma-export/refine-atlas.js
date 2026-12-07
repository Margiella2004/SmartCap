const assets=ASSET_MAP;
const uploaded=UPLOADS;
const ink=$fig.getVar('VariableID:7:6'),paper=$fig.getVar('VariableID:7:7'),grey=$fig.getVar('VariableID:7:8');
const paint=v=>[{type:'SOLID',color:v}];
const txt=(s,size=17,color=ink)=>$fig.text({name:s,characters:s,fontName:{family:'SF Pro',style:'Regular'},fontSize:size,textAutoResize:'HEIGHT',layoutSizingHorizontal:'FILL',fills:paint(color)});
const col=(children,opts={})=>$fig.autoLayout({layoutMode:'VERTICAL',layoutSizingHorizontal:'FILL',itemSpacing:12,fills:[],...opts},children);
const image=(name,w,h)=>$fig.rectangle({name:'3D capture / '+name,width:w,height:h,fills:[{type:'IMAGE',imageHash:assets[name],scaleMode:'FIT'}]});
// Replace content crops; text around each illustration remains editable.
for(const name of ['bottle-dark','bottle-light','room-plan','scan-ready-art'])$fig.query('RECTANGLE[name="Captured content asset / '+name+'"]').set({fills:[{type:'IMAGE',imageHash:assets[name],scaleMode:'FIT'}]});
// Make pairing product scale and the connected device card match the app.
$fig.query('RECTANGLE[name="Captured content asset / bottle-dark"]').set({height:300});
const card=$fig.query('TEXT', $fig.get('7:117')).filter(n=>n.characters==='Your cap\n30 pills · Battery 100%').first();
if(card)card.replace(col([txt('Your cap',17),txt('30 pills · Battery 100%',13,grey)],{name:'Connected device card',paddingLeft:20,paddingRight:20,paddingTop:20,paddingBottom:20,cornerRadius:18,fills:paint($fig.getVar('VariableID:7:9'))}));
// Preserve the source's selected choices and dose tag.
for(const id of ['7:279','7:309']){
 const s=$fig.get(id);const selected=id==='7:279'?'Morning':'Not sure  ✓';
 const instance=s.query('INSTANCE').filter(n=>n.name!=='iOS status bar'&&n.query('TEXT').values(['characters']).some(t=>t.characters===selected)).first();
 if(instance){instance.set({fills:paint(ink)});instance.query('TEXT').set({fills:paint(paper)});}
}
const dose=$fig.get('7:340').query('INSTANCE').filter(n=>n.query('TEXT').values(['characters']).some(t=>t.characters==='Your dose')).first();
if(dose){dose.set({fills:paint(ink)});dose.query('TEXT').set({fills:paint(paper)});}
// Native system status symbols use the app palette in both light/dark states.
for(const screen of figma.currentPage.query('FRAME').filter(n=>/^(A|B\d|C\d?|D\d?|E|F|G|H\d[a-z]?|J|K|L\d|M\d?|N\d|S\d|Q\d?) \/ /.test(n.name))){
 for(const sb of screen.query('INSTANCE[name="iOS status bar"]')){
   for(const n of sb.query('TEXT, VECTOR, RECTANGLE'))if('fills' in n&&Array.isArray(n.fills)&&n.fills.length)$fig.get(n.id).set({fills:paint(ink)});
   $fig.query('RECTANGLE[name="Border"]',sb).set({strokes:paint(ink)});
 }
}
// Scan content is over the live camera on-device; the simulator is a grey field.
for(const [id,contentID,stage] of [['7:488','7:501','01-scanning'],['7:539','7:552','03-scanning-walls']]){
 $fig.get(id).set({fills:[figma.util.solidPaint('#292929')]});
 $fig.get(contentID).replace(col([
   col([txt(id==='7:488'?'Start in the bedroom':'Looks good',17,paper)],{name:'Scan instruction bubble',paddingTop:13,paddingBottom:13,paddingLeft:22,paddingRight:22,cornerRadius:26,fills:paint(ink),counterAxisAlignItems:'CENTER'}),
   col([],{layoutSizingVertical:'FILL'}),
   $fig.autoLayout({layoutMode:'HORIZONTAL',layoutSizingHorizontal:'FILL',primaryAxisAlignItems:'SPACE_BETWEEN',counterAxisAlignItems:'END',fills:[]},[col([txt('◉ Bedroom',13),txt('○ Bathroom',13,grey),txt('○ Kitchen',13,grey)],{width:160,layoutSizingHorizontal:'FIXED',itemSpacing:6}),image(stage,152,124)])
 ],{name:'Screen content',layoutSizingVertical:'FILL',paddingLeft:24,paddingRight:24,paddingBottom:18}));
 const nav=$fig.get(id).query('FRAME[name="Navigation"]').first();if(nav)nav.query('TEXT').set({characters:figma.util.getSfSymbolCharacter('xmark')});
}
// Paused scan: dimmed background and a white bottom panel, as in the app.
$fig.get('7:527').replace(col([txt('Scanning the kitchen',17),col([],{layoutSizingVertical:'FILL'})],{name:'Paused camera background',layoutSizingVertical:'FILL',paddingLeft:24,paddingRight:24}));
const pause=$fig.get('7:530');
pause.set({paddingTop:28,paddingBottom:34,topLeftRadius:28,topRightRadius:28,fills:[figma.util.solidPaint('#FFFFFF')]});
pause.addAt(0,txt('Scan paused',28));pause.addAt(1,txt('You were scanning the kitchen. Rooms you finished are saved.',17));
await $fig.done();
const collection=await figma.variables.getVariableCollectionByIdAsync('VariableCollectionId:7:5');const light=collection?.modes.find(m=>m.name==='Light');
if(collection&&light)pause.node.setExplicitVariableModeForCollection(collection,light.modeId);
// Space navigation, rotation and angle controls remain editable.
for(const [id,navID]of[['7:612','7:623'],['7:637',null]]){
 const s=$fig.get(id);const nav=navID?$fig.get(navID):s.query('FRAME[name="Navigation"]').first();
 if(nav)nav.replace($fig.autoLayout({name:'Space view toggle',layoutMode:'HORIZONTAL',layoutSizingHorizontal:'FILL',primaryAxisAlignItems:'MAX',paddingRight:24,paddingBottom:12,fills:[]},[txt('3D     Top',15)]));
 const foot=s.query('FRAME[name="Footer"]').first();if(foot)foot.addAt(0,$fig.autoLayout({name:'Rotate model controls',layoutMode:'HORIZONTAL',layoutSizingHorizontal:'FILL',primaryAxisAlignItems:'SPACE_BETWEEN',fills:[]},[txt(figma.util.getSfSymbolCharacter('arrow.counterclockwise'),22),txt(figma.util.getSfSymbolCharacter('arrow.clockwise'),22)]));
}
// Model captures are snapshots of discrete moments, not arbitrary animation frames.
const stages=[['01-scanning','Scan begins · footprint'],['02-scanning-floor','Scan underway · bedroom'],['03-scanning-walls','Bedroom furniture visible'],['04-scanning-furniture','Bedroom ready · another angle'],['05-scanning-room-complete','Bedroom saved · next room'],['space-overview','Full apartment · overview'],['space-focused','Kitchen · focused view']];
const gallery=col([txt('08 · 3D state captures',32),txt('Captured from the running simulator. The miniature turns continuously; these are representative moments. No live camera is available in the simulator.',17),$fig.autoLayout({name:'3D snapshots',layoutMode:'HORIZONTAL',itemSpacing:24,fills:[]},stages.map(([name,label])=>col([txt(label,18),image(name,300,260)],{name:label,width:300,layoutSizingHorizontal:'FIXED'})))],{name:'08 · 3D state captures',x:300,y:8470,width:2300,layoutSizingHorizontal:'FIXED'});
// Remove temporary upload placements after their hashes have been applied.
for(const id of uploaded)$fig.get(id).remove();
await $fig.done();
const screens=figma.currentPage.query('FRAME').filter(n=>/^(A|B\d|C\d?|D\d?|E|F|G|H\d[a-z]?|J|K|L\d|M\d?|N\d|S\d|Q\d?) \/ /.test(n.name));
const audit=[];for(const s of screens){const nodes=s.query('*');const types={};for(const n of nodes)types[n.type]=(types[n.type]||0)+1;const images=nodes.filter(n=>'fills'in n&&Array.isArray(n.fills)&&n.fills.some(p=>p.type==='IMAGE')).values(['id','name','type','width','height']);audit.push({id:s.id,name:s.name,width:s.width,height:s.height,descendants:nodes.length,types,images});}
const customText=figma.currentPage.query('TEXT').filter(n=>!n.id.startsWith('I'));const fontFamilies=new Set();for(const n of customText){for(const segment of n.getStyledTextSegments(['fontName']))fontFamilies.add(segment.fontName.family);}
return {gallery:gallery.id,screens:audit,fontFamilies:[...fontFamilies],screenCount:audit.length};
