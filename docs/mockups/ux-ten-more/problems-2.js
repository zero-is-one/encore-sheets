/* Problems 6 to 10. */

/* ---- 6. Setlist length ---- */
{const base=[['Minuet in G','1:40'],['Musette in D','1:10'],['Polonaise','2:05'],['March in D','1:30']];
const play='<span class="btn a">Play</span>';
const rows=(end='')=>base.map(([t,l],n)=>row(`<span class="n">${n+1}</span>`,t,'',`<span class="v">${l}</span>`)).join('')+row('<span class="n">5</span>','Solo per il cembalo','',end,'sel');
const foot=(t)=>`<div class="r" style="min-height:30px"><span class="g" style="color:var(--t2)">${t}</span></div>`;
const ed=(t,end)=>pop('',hd('Spring recital',play)+foot(t)+rows(end));
P.push({t:'One piece without a length hides the setlist’s total',
why:'“Will this fit in 45 minutes?” is the first question about any program. Encore adds the lengths up in the setlist editor, but only when every piece has one. Add a single piece without a length and the total vanishes. Nothing says why, or which piece is the cause.',
rec:'I’d build A first, then let its warning open B’s field right on the row. Together they answer the question and fix the gap in one place.',
src:['lib/features/setlists/setlist_editor_model.dart:149','lib/features/setlists/widgets/running_order_pane.dart:153'],
now:{d:'Add the fifth piece and watch the line under the name.',
 h:at('0',pop('',hd('Spring recital',play)+foot('4 pieces · 8 pages · 6 min')+base.map(([t],n)=>row(`<span class="n">${n+1}</span>`,t)).join('')+go('1',ic('plus')+'<span class="g">Add Solo per il cembalo</span>','r hint')))+at('1',pop('',hd('Spring recital',play)+foot('5 pieces · 10 pages')+base.map(([t],n)=>row(`<span class="n">${n+1}</span>`,t)).join('')+row('<span class="n">5</span>','Solo per il cembalo','','','sel')))},
o:[
{t:'Say what is known',d:'The total stays and says what’s missing: “over 6 min, 1 without a length”. Tap it to light up those pieces.',cost:'Still leaves you to look up the length.',
 h:at('0',ed(`5 pieces · over 6 min · ${go('1','1 without a length','am hint','style="border-radius:5px;padding:2px 5px"')}`))+at('1',ed(`5 pieces · over 6 min · <span class="am">1 without a length</span>`,'<span class="chip a">No length</span>'))},
{t:'Fill it in on the row',d:'A row without a length has a “+ length” button. Set it there, and it’s saved in the score’s details too.',cost:'Rows get busier while lengths are missing.',
 h:at('0',ed('5 pieces · 10 pages',go('1','+ length','chip a hint','style="min-height:28px"')))+at('1',ed('5 pieces · 10 pages')+pop('right:22px;bottom:18px;width:236px',`<div class="lab">LENGTH</div><div class="acts" style="justify-content:space-between;padding-top:2px">${step(3,1,'min')}${go('2','Set','btn a hint')}</div>`))+at('2',ed('5 pieces · 10 pages · <b style="color:#fff">9 min</b>','<span class="v">3:00</span>'))},
{t:'Estimate from the pages',d:'A missing length is estimated from the page count and the pace of your other pieces. It shows in italics with “about”.',cost:'Can be well off for slow pieces and repeats.',
 h:ed('5 pieces · 10 pages · <i style="color:#fff">about 8 min</i>',go('1','<i>≈ 1:36</i>','chip hint'))+at('1',toast('2 pages at your usual 48 seconds a page'))},
{t:'Learn it from playing',d:'After you play a piece from first page to last, Encore offers the time it took. No stopwatch and no typing.',cost:'Asks after playing, so it must keep quiet in performance mode.',
 h:at('0',paper(under,{t:'Solo per il cembalo'})+bar('Solo per il cembalo')+toast('You played this in 2:48',go('1','Save as length','hint')))+at('1',ed('5 pieces · 10 pages · <b style="color:#fff">9 min</b>','<span class="v">2:48</span>'))},
{t:'A target to fill',d:'Give the setlist a time slot. A bar fills as you add pieces and hatches the ones with no length, so you see the room left.',cost:'Takes a row, and only matters when there’s a slot to fit.',
 h:pop('',hd('Spring recital',play)+`<div class="pad"><div style="display:flex;justify-content:space-between;font-size:12.5px;margin-bottom:6px"><span>6 min + 1 unknown</span><span class="am">Slot: 10 min</span></div><div style="height:14px;border-radius:5px;background:#ffffff17;display:flex;overflow:hidden;gap:2px">${[16.7,11.7,20.8,15].map(w=>`<i style="width:${w}%;background:var(--amber)"></i>`).join('')}<i style="width:15%;background:repeating-linear-gradient(135deg,#f5b84199 0 4px,#f5b84133 4px 8px)"></i></div></div>`+rows('<span class="chip a">No length</span>'))}
]})}

/* ---- 7. Logbook ---- */
{const V=[16,12,20,9,14,100,11],W=[27,20,33,15,23,100,18],G=[80,60,100,45,70,42,55];
const bars=(v)=>`<div style="display:flex;align-items:flex-end;gap:7px;height:74px;padding:0 14px;flex:none">${v.map((h,i)=>`<i style="flex:1;height:${h}%;border-radius:3px 3px 0 0;background:${i==5?'var(--amber)':'#ffffff33'}"></i>`).join('')}</div>`;
const day=(v,inner)=>pop('',hd('Logbook',ic('x'))+bars(v)+`<div class="lab" style="padding-top:12px">WED 16 DECEMBER</div>`+inner);
const time=(t)=>`<span class="v" style="color:#fff">${t}</span>`;
const rest=row('','Musette in D','',time('15m'))+row('','Polonaise','',time('10m'));
P.push({t:'The Logbook counts an open score as practice, and you can’t correct it',
why:'While a score is open and the app is in front, the log adds 30 seconds every 30 seconds, playing or not. The screen stays on by default, so a tablet left on the stand over dinner logs hours. That goes into goals, charts and the report for your teacher. Nothing in the Logbook changes or removes an entry, or adds practice done away from the tablet. Only a connected AI assistant can do that.',
rec:'I’d build A. The code to correct and erase entries already exists for AI assistants, so it needs a screen only. B then removes most of the wrong entries at the source.',
src:['lib/features/reader/reader_screen.dart:371','lib/features/reader/reader_system.dart:139','lib/features/logbook/practice_log.dart:127'],
now:{d:'The tablet stayed on the piano through dinner. Tapping the entry only charts it; there’s no edit.',
 h:day(V,row('','Minuet in G','',time('3h 40m'),'sel')+rest)},
o:[
{t:'Tap an entry to fix it',d:'A pencil on each entry opens its minutes. Change them or remove the entry; the charts, goals and reports follow. The message has Undo.',cost:'You must notice the wrong day yourself.',
 h:at('0',day(V,row('','Minuet in G','',time('3h 40m')+go('1',ic('pen'),'hint','aria-label="Edit entry" style="padding:5px;border-radius:7px"'),'sel')+rest))+at('1',day(V,`<div class="r sel"><span class="g">Minuet in G</span>${step(35,5,'min')}</div><div class="acts">${go('2','Remove','btn ro')}<span class="sp"></span>${go('0','Cancel')}${go('3','Save','btn a hint')}</div>`))+at('3',day(W,row('','Minuet in G','',time('<span data-m>35m</span>'),'sel')+rest)+toast('Entry changed',go('0','Undo','')))+at('2',day(G,rest)+toast('Entry removed',go('0','Undo','')))},
{t:'Stop counting when nothing happens',d:'After a few minutes with no touch, page turn, tool or pedal, the log pauses by itself. The next touch starts it again.',cost:'A long memorizing session on one page is cut short, so the wait must be adjustable.',
 h:pop('',hd('Logbook',ic('x'))+row('','Keep a practice log','',sw(true,'Keep a practice log'))+row('','Pause when nothing happens for')+`<div class="pad">${seg(['5 min','10 min','20 min','Never'],1)}</div><div class="lab" style="padding-top:16px">WEDNESDAY, MINUET IN G</div><div class="pad"><div style="display:flex;height:28px;border-radius:6px;overflow:hidden;font-size:12px;text-align:center;line-height:28px"><span style="width:20%;background:var(--amber);color:var(--ink)">35m</span><span style="flex:1;background:repeating-linear-gradient(135deg,#ffffff1f 0 5px,#ffffff0d 5px 10px)">paused 3h 5m</span></div><div style="display:flex;justify-content:space-between;margin-top:4px" class="v"><span>18:10</span><span>21:50</span></div></div>`)},
{t:'Add practice by hand',d:'An Add button for time away from the tablet: scales, a lesson, a rehearsal from paper. It counts toward goals.',cost:'Adds missing time but leaves the wrong time in.',
 h:at('0',day([...G.slice(0,5),42,55],rest+go('1',ic('plus')+'<span class="g">Add practice…</span>','r am hint')))+at('1',pop('',hd('Add practice')+`<div class="lab">WHAT</div><div class="pad"><div class="fld">Scales and arpeggios</div></div><div class="lab">HOW LONG</div><div class="pad">${step(20,5,'min')}</div><div class="lab">WHEN</div><div class="pad">${seg(['Today','Yesterday','Pick a day…'])}</div><div class="acts">${go('0','Cancel')}${go('2','Add','btn a hint')}</div>`))+at('2',day([...G.slice(0,5),76,55],row('','Scales and arpeggios','Added by hand','','sel')+rest))},
{t:'Ask about odd days',d:'When one page stayed open far longer than usual, the Logbook asks at the top and suggests a time based on your last page turn.',cost:'A question to answer, and it only appears in the Logbook.',
 h:at('0',pop('',hd('Logbook',ic('x'))+`<div style="margin:0 12px 10px;padding:10px 12px;border-radius:10px;background:#f5b84117"><b style="color:#fff;font-weight:600">3h 40m on Minuet in G?</b><div class="sm" style="font-size:12.5px;margin:3px 0 8px">On Wednesday your last page turn was after 35 minutes.</div><div style="display:flex;gap:8px">${go('1','Make it 35m','btn a hint')}${go('2','It’s right')}</div></div>`+bars(V)+`<div class="lab" style="padding-top:12px">WED 16 DECEMBER</div>`+row('','Minuet in G','',time('3h 40m'))))+at('1',day(W,row('','Minuet in G','',time('35m'),'sel')+rest)+toast('Changed to 35m',go('0','Undo','')))+at('2',day(V,row('','Minuet in G','',time('3h 40m'),'sel')+rest))},
{t:'A practice session you start',d:'Nothing counts until you tap Start session in Practice. The clock shows while it runs, and the log takes only that time.',cost:'Exact, but forget to start and the day is empty.',
 h:paper(under)+bar('Minuet in G',{prac:`<span class="ib on">${ic('clock')}</span>`})+pop('right:10px;top:50px;width:236px',`<div class="lab">PRACTICE SESSION</div>`+at('0',`<div class="pad"><b style="font-size:32px;color:#fff">0:00</b><div class="v">Goal today: 30m</div></div><div class="acts">${go('1',ic('play')+'Start session','btn a hint','style="flex:1"')}</div>`)+at('1',`<div class="pad"><b style="font-size:32px;color:#fff">12:40</b><div class="pg" style="margin-top:6px"><i style="width:42%"></i></div><div class="v" style="margin-top:5px">17m to today’s goal</div></div><div class="acts">${go('0',ic('stop')+'Finish','btn','style="flex:1"')}</div>`))}
]})}

/* ---- 8. Import holds the app ---- */
{const ring=(cls='')=>go('m','<span class="ring"></span>','ib '+cls,'aria-label="Import running, 68 of 212"');
const pg='<div class="pg"><i style="width:32%"></i></div>',file='Schumann - Album fuer die Jugend.pdf';
const prog=(btns)=>`<div class="scrim"></div>`+pop('left:34px;right:34px;top:92px',hd('Importing 68 of 212')+`<div class="pad"><span class="v">${file}</span><div style="margin-top:9px">${pg}</div></div><div class="acts">${btns}</div>`);
const back=paper(under)+bar('Minuet in G');
P.push({t:'A big import takes the whole app until it’s done',
why:'The progress window covers the reader and can’t be put away. Cancel is its only button. Someone moving in with 200 PDFs watches a bar instead of playing the ones that already arrived.',
rec:'I’d build A. A small import still finishes in its window as it does now, and a long one gets out of the way when you ask.',
src:['lib/features/import/widgets/import_run_dialog.dart:23'],
now:{d:'You can wait or cancel.',h:back+prog('<span class="btn">Cancel</span>')},
o:[
{t:'Keep reading',d:'A second button folds the window into the Import button, which becomes a progress ring. Tap the ring to get the window back.',cost:'The library grows while you browse it.',
 h:at('0 m',back+prog(`<span class="btn">Cancel</span>${go('1','Keep reading','btn a hint')}`))+at('1',paper(under)+bar('Minuet in G',{imp:ring('hint')}))},
{t:'Never a window',d:'After Import settings you’re back in the music at once. The ring shows progress, and a message tells you when it’s done or what failed.',cost:'For one or two files, the change is easy to miss.',
 h:at('0 m',paper(under)+bar('Minuet in G',{imp:ring('hint')}))+at('0',toast('Importing 212 files. Keep playing.'))+at('m',pop('left:60px;top:50px;width:260px',row('','68 of 212',file)+`<div class="pad">${pg}</div><div class="acts" style="padding-top:2px">${go('d','Show the end')}</div>`))+at('d',back+toast('209 scores added, 3 failed',go('w','See why','hint')))+at('w',back+pop('left:44px;right:44px;top:80px',hd('3 failed')+['choir_old.pdf','etude 4.pdf','duet.pdf'].map((n,i)=>row(`<span class="ro">${ic('warn')}</span>`,n,i==1?'The file is empty':'Needs a password')).join('')+`<div class="acts">${go('d','Close')}</div>`))},
{t:'Play what has arrived',d:'The window lists scores as they come in. Tap one to open it; the rest carry on.',cost:'Still in the way until you pick something.',
 h:at('0 m',back+'<div class="scrim"></div>'+pop('left:34px;right:34px;top:24px;bottom:24px',hd('Importing 68 of 212')+`<div class="pad">${pg}</div><div class="lab">READY TO PLAY</div>`+['Album for the Young','Arabesque','Polonaise'].map((t,i)=>i==1?go('1',cov({t})+`<span class="g">${t}</span>`+ic('next'),'r hint'):row(cov({t}),t,'',ic('next'))).join('')+`<div class="acts"><span class="btn">Cancel</span></div>`))+at('1',paper(under,{t:'Arabesque'})+bar('Arabesque',{imp:ring('hint')}))},
{t:'A strip along the bottom',d:'Progress sits in a strip along the bottom with a count and Cancel. The page stays free to turn.',cost:'Takes a strip of screen for the whole import.',
 h:back+`<div style="position:absolute;inset:auto 0 0;height:44px;background:var(--ink);border-top:1px solid var(--line);display:flex;align-items:center;gap:12px;padding:0 14px"><span class="v" style="color:#fff">68 of 212</span><div class="sp">${pg}</div><span class="am" style="font-weight:600">Cancel</span></div>`},
{t:'A queue in the Import menu',d:'The menu shows what’s running, what failed and what finished. Add another batch while the first one works.',cost:'The most to build, and few people import two batches at once.',
 h:paper(under)+bar('Minuet in G',{imp:`<span class="ib on">${ic('imp')}</span>`})+pop('left:60px;top:50px;width:270px;bottom:8px',`<div class="lab">NOW</div>`+row('<span class="ring"></span>','Lesson books','68 of 212',ic('x'))+row(ic('clock'),'From Dropbox','Waiting · 14 files',ic('x'))+`<div class="lab">EARLIER TODAY</div>`+row(`<span class="ro">${ic('warn')}</span>`,'Choir folder','31 added, 2 failed','<span class="am">Retry</span>')+`<div class="line"></div>`+row(ic('file'),'From Files')+row(ic('eye'),'Scan with camera'))}
]})}

/* ---- 9. After a big import ---- */
{const news=[['Ballade','Burgmüller'],['scan0047'],['Sonatina Op. 36 No. 1','Clementi'],['page_12 final']];
const nrow=([t,c])=>row(cov({t:c?t:' '}),t,c||'<span class="am">No composer</span>',ic('dots'));
const others=[['Album for the Young','Schumann'],['Allemande','Bach'],['Arabesque','Burgmüller'],['Ave Maria','Schubert'],['Ballade','Burgmüller']];
const lib=(top='',body='',n=340)=>paper(under)+bar('Minuet in G',{on:0})+pop('left:8px;top:50px;width:316px;bottom:8px',hd('Scores',`<span class="v">${n}</span>`)+top+`<div class="scroll">${body||others.map(nrow).join('')}</div>`);
P.push({t:'After importing 24 scores, you’re left to find them',
why:'One new score opens by itself. Several give a message, “24 scores added”, that’s gone in seconds. They’re then scattered A to Z among everything else, some still called scan0047. You can sort by date added or filter on Created if you think of it, but no filter finds scores that lack a composer or genre.',
rec:'I’d build A: one button on a message that already exists. D is worth adding on its own, because old libraries have gaps too.',
src:['lib/features/import/import_actions.dart:179','lib/features/reader/widgets/import_popover.dart:211','lib/features/reader/browse/filters/score_filters.dart:45'],
now:{d:'The message goes, and the list looks as it did. Open Scores.',
 h:at('0',paper(under)+bar('Minuet in G').replace(`<span class="ib ">${ic('music')}</span>`,go('1',ic('music'),'ib hint','aria-label="Scores"'))+toast('24 scores added'))+at('1',lib())},
o:[
{t:'“Show them” on the message',d:'The message gets a button that opens Scores showing only this import. A chip at the top says so, and its ✕ returns to everything.',cost:'Miss the message and the shortcut is gone.',
 h:at('0',paper(under)+bar('Minuet in G')+toast('24 scores added',go('1','Show them','hint')))+at('1',lib(`<div class="pad">${go('2','Added just now '+ic('x','width:12px'),'chip a','style="min-height:28px"')}</div>`,news.map(nrow).join(''),24))+at('2',lib())},
{t:'A New group on top',d:'Scores starts with the ones you haven’t opened yet. Each leaves the group once you open it.',cost:'After moving 200 scores in, New stays long for months.',
 h:lib('',`<div class="lab am">NEW · 24</div>`+at('0',news.slice(0,2).map(nrow).join('')+go('1',`<span class="g">Show all 24</span>${ic('down')}`,'r am hint'))+at('1',news.map(nrow).join(''))+`<div class="lab">A</div>`+others.slice(0,2).map(nrow).join(''))},
{t:'Tidy up in a table',d:'The import ends on a table of the new scores with the gaps marked. Type straight into it, or fill one composer down the column.',cost:'A lot at once right after an import. Skip must be easy.',
 h:pop('',hd('24 added, 9 need a composer')+`<div style="display:grid;grid-template-columns:1.2fr 1fr;gap:6px;padding:0 14px"><span class="v">Title</span><span class="v">Composer</span>${news.map(([t,c])=>`<div class="fld"><span style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap">${t}</span></div>${c?`<div class="fld">${c}</div>`:`<div class="fld miss" data-in="0">Add</div><div class="fld" data-in="1">Burgmüller</div>`}`).join('')}</div><div class="acts">${at('0',go('1','Fill with Burgmüller','btn hint'))}<span class="btn">Skip</span><span class="btn a">Done</span></div>`)},
{t:'A Missing filter',d:'Filters gets a Missing section with a count for each gap. Works for the whole library, not just the last import.',cost:'Doesn’t show what’s new, only what’s incomplete.',
 h:at('0',pop('',hd('Filters',ic('x'))+`<div class="lab">GENRE</div><div class="pad" style="display:flex;gap:6px"><span class="chip">Baroque</span><span class="chip">Romantic</span><span class="chip">Folk</span></div><div class="lab">MISSING</div>`+go('1','<span class="g">No composer</span><span class="v">31</span>','r hint')+row('','No genre','','<span class="v">112</span>')+row('','No key','','<span class="v">204</span>')+row('','No length','','<span class="v">187</span>')))+at('1',lib(`<div class="pad">${go('0','No composer '+ic('x','width:12px'),'chip a','style="min-height:28px"')}</div>`,[...news.filter(n=>!n[1]),['Lullaby in F'],['duet part 2']].map(nrow).join(''),31))},
{t:'One at a time, with the page',d:'A card for each score that needs a name shows its first page, so you can read the title off the music. Next moves on.',cost:'Slow for hundreds, pleasant for a handful of scans.',
 h:pop('',hd('Name your scans','<span class="v">1 of 9</span>')+`<div style="display:flex;gap:14px;padding:0 14px"><div style="width:158px;height:206px;border-radius:3px;overflow:hidden;flex:none">${sheet()}</div><div class="sp" style="display:flex;flex-direction:column;gap:6px;min-width:0"><span class="v">Title</span><div class="fld miss" data-in="0">scan0047</div><div class="fld" data-in="1">Minuet in G</div><span class="v">Composer</span><div class="fld miss" data-in="0">Add</div><div class="fld" data-in="1">Petzold</div>${at('0',go('1','Type them in','btn hint','style="margin-top:6px"'))}</div></div><div class="acts"><span class="btn">Skip</span><span class="btn a">Next</span></div>`)}
]})}

/* ---- 10. Search misses your own words ---- */
{const H='<span class="hl">bowing</span>';
const q=`<div class="pad" style="padding-top:12px"><div class="fld">${ic('search')}<span class="sp" style="color:#fff">bowing</span>${ic('x')}</div></div>`;
const tabs=(on)=>`<div class="pad">${seg(['All','Scores','Setlists','Tools'],on)}</div>`;
const hits=[['text',`new ${H} here, up at bar 9`,'Typed on Minuet in G · p. 1'],['mark',`Tricky ${H}`,'Bookmark in Polonaise · p. 2'],['note',`Ask Ana about ${H}`,'Practice note in Musette in D · p. 1']];
const hr=([i,t,s])=>row(`<span class="am">${ic(i)}</span>`,t,s,ic('next'));
const none=`<div style="text-align:center;padding:34px 20px;color:var(--t2)">Nothing matches “bowing”</div>`;
P.push({t:'Library search skips everything you wrote yourself',
why:'Search in the top bar looks at titles, composers, genres, tags and the words printed in your PDFs. It passes over the text you typed on a page, ordinary bookmarks, practice notes and notes behind buttons. Find in score does read typed text and bookmarks, but only in the score or setlist you have open, so you need to know where you wrote it.',
rec:'I’d build A. It keeps the one ranked list you chose for search and adds a group below the scores.',
src:['lib/features/reader/settings/general_settings.dart:166','lib/features/reader/search/search_popover.dart:183'],
now:{d:'“bowing” is on three pages in your own notes. Search finds none of them.',h:pop('',q+tabs(0)+none)},
o:[
{t:'Your notes as a group',d:'The list gains a group called Your notes. Each result shows the words, what kind of note it is and the page it opens.',cost:'A longer list for common words, so it sits below scores.',
 h:at('0',pop('',q+tabs(0)+`<div class="lab">YOUR NOTES · 3</div>`+go('1',`<span class="am">${ic('text')}</span><span class="g">${hits[0][1]}<small>${hits[0][2]}</small></span>${ic('next')}`,'r hint')+hr(hits[1])+hr(hits[2])))+at('1',`<div class="paper" style="${under}">${sheet({ink:['fing']})}<span style="position:absolute;left:32px;top:88px;font:18px/1.1 var(--hand);color:#1f5fbf;outline:2px solid var(--amber);outline-offset:2px;border-radius:2px;background:var(--paper)">new bowing here, up at bar 9</span></div>`+bar('Minuet in G',{on:2}))},
{t:'A Notes tab',d:'All stays as it is. A new tab beside Scores and Setlists holds only what you wrote, with a count when it has matches.',cost:'You have to look at the tab when All shows nothing.',
 h:pop('',q+`<div class="pad">${seg([['All','0'],'Scores','Setlists','Tools',['Notes 3','n']],0,4)}</div>`+at('0',none)+at('n',hits.map(hr).join('')))},
{t:'Fold the matches into the score',d:'Results stay a list of scores. A score matched by your notes says how many places, and opens to show them.',cost:'One more tap to the words themselves.',
 h:pop('',q+tabs(1)+at('0',go('1',cov()+'<span class="g">Minuet in G<small class="am">2 places in your notes</small></span>'+ic('down'),'r hint'))+at('1',go('0',cov()+'<span class="g">Minuet in G<small class="am">2 places in your notes</small></span>'+ic('down','transform:rotate(180deg)'),'r')+`<div style="padding-left:30px">${hr(['text',`new ${H} here, up at bar 9`,'p. 1'])}${hr(['note',`Slower ${H} at the end`,'p. 2'])}</div>`)+row(cov({t:'Polonaise'}),'Polonaise','<span class="am">1 place in your notes</span>',ic('down')))},
{t:'Offer it at the end',d:'Search works as now. When your notes hold matches, the last line says so and opens them. It never pushes a score down.',cost:'Your own words come last, even when they’re the only match.',
 h:pop('',q+tabs(0)+at('0',none+`<div class="pad">${go('1','3 matches in your own notes','btn hint','style="width:100%"')}</div>`)+at('1',`<div class="lab">IN YOUR OWN NOTES</div>`+hits.map(hr).join('')))},
{t:'All your notes in one place',d:'Practice › Notes gets an Every score view: all your notes, newest first, with its own search. Good for planning a week of practice too.',cost:'A second place to search, away from the one people try first.',
 h:paper(under)+bar('Minuet in G',{prac:`<span class="ib on">${ic('metro')}</span>`})+pop('right:10px;top:50px;width:300px;bottom:8px',hd('Notes')+`<div class="pad">${seg([['This score','0'],['Every score','1']],0,1)}</div>`+at('0',row(`<span class="am">${ic('note')}</span>`,'Left hand alone, bars 5 to 8','p. 1'))+at('1',`<div class="pad"><div class="fld">${ic('search')}<span class="v">Search your notes</span></div></div><div class="scroll">${[['Ask Ana about bowing','Musette in D · p. 1'],['Left hand alone, bars 5 to 8','Minuet in G · p. 1'],['Slower trill, count it','Polonaise · p. 2']].map(([a,b])=>row(`<span class="am">${ic('note')}</span>`,a,b,ic('next'))).join('')}</div>`))}
]})}
