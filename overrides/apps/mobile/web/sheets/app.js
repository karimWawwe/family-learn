'use strict';
// Family Learn - printable-style practice sheets (maths stages are generated, Arabic is in content.js).
const NAMES={3:'الصف الثالث',6:'الصف السادس'};
const OPS=[['sub','−','الطرح','Subtraction'],['add','+','الجمع','Addition'],['mul','×','الضرب','Multiplication'],['div','÷','القسمة','Division'],['ar','ع','العربي','']];
// ---------------------------------------------------------------- helpers
const rng=s=>()=>{s|=0;s=s+0x6D2B79F5|0;let t=Math.imul(s^s>>>15,1|s);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296};
const gcd=(a,b)=>b?gcd(b,a%b):a,lcm=(a,b)=>a/gcd(a,b)*b;
const B=t=>`<bdi>${t}</bdi>`;
const dec=(n,d)=>{if(!d)return String(n);let s=String(n).padStart(d+1,'0');s=s.slice(0,-d)+'.'+s.slice(-d);return s.replace(/\.?0+$/,'')};
const fr=(n,d)=>`<span class="fr"><span>${n}</span><span>${d}</span></span>`;
const mix=(w,n,d)=>(w?`<span>${w}</span>`:'')+(n?fr(n,d):'')||'0';
const mixT=(w,n,d)=>n?(w?w+' ':'')+n+'/'+d:String(w);
const PL={'0':'الآحاد','1':'العشرات','2':'المئات','3':'الآلاف','4':'عشرات الآلاف','5':'مئات الآلاف','-1':'الأجزاء من عشرة','-2':'الأجزاء من مئة'};
const col=i=>`color:var(--p${((i%6)+6)%6})`;
// Column addition / subtraction. a, b are integers scaled by 10^d.
function column(op,a,b,d=0){
 const r=op==='−'?a-b:a+b,L=Math.max(String(a).length,String(b).length,String(r).length,d+1);
 const D=n=>String(n).padStart(L,'0').split('').map(Number),A=D(a),Bq=D(b),R=D(r),v=[...A],car=Array(L).fill(0),st=[];
 for(let i=L-1;i>=0;i--){const p=L-1-i-d;
  if(op==='−'){let bor=v[i]<Bq[i];if(bor){v[i]+=10;v[i-1]--}
   if(!(p>0&&a<10**(L-1-i)))st.push(`<span style="${col(p)}">${PL[p]}</span>: ${B(`${v[i]} − ${Bq[i]} = ${v[i]-Bq[i]}`)}${bor?' <span style="color:var(--r)">استلفنا 10</span>':''}`)}
  else{const s=A[i]+Bq[i]+car[i],c=s>9?1:0;if(c&&i)car[i-1]=1;
   if(!(A[i]===0&&Bq[i]===0&&car[i]&&10**(L-1-i)>Math.max(a,b)))if(!(10**(L-1-i)>Math.max(a,b)&&p>0))st.push(`<span style="${col(p)}">${PL[p]}</span>: ${B(`${car[i]?car[i]+' + ':''}${A[i]} + ${Bq[i]} = ${s}`)}${c?` نكتب ${s-10} <span style="color:var(--r)">ونحمل 1</span>`:''}`)}}
 const top=n=>10**0&&n,vis=(n,i)=>{const p=L-1-i;return p<=d||n>=10**p};
 const line=(X,n,cl)=>X.map((x,i)=>`${d&&i===L-d?`<span class="${cl&&cl(-1)||''}">.</span>`:''}<span style="${col(L-1-i-d)}" class="${cl?cl(i):''}">${vis(n,i)?x:''}</span>`).join('');
 const marks=A.map((x,i)=>`${d&&i===L-d?'<i></i>':''}<i class="v">${op==='−'?(v[i]!==x&&vis(a,i)?v[i]:''):(car[i]?'1':'')}</i>`).join('');
 const W=L>5?26:34,cols=`24px ${Array.from({length:L},(_,i)=>(d&&i===L-d?'12px ':'')+W+'px').join(' ')}`;
 return{key:a+op+b,ans:dec(r,d),val:r/10**d,ck:[op,a/10**d,b/10**d],
  html:`<div class="m" style="grid-template-columns:${cols}"><i></i>${marks}<span></span>${line(A,a)}<span>${op}</span>${line(Bq,b)}<hr><span></span>${line(R,r,()=>'v')}</div>`,why:st.join('<br>')}}
const DOTC=['p0','p1','p2','p3','p4','p5'];
const dots=(g,n)=>g*n>60||g>10||!g||!n?'':`<div class="dots">${Array.from({length:g},(_,k)=>`<div style="color:var(--${DOTC[k%6]})">${'<i></i>'.repeat(n)}</div>`).join('')}</div>`;
const line=(q,a)=>`<div class="h">${q}<span>=</span><span class="box"><span class="v" style="color:var(--okt)">${a}</span></span></div>`;
const fact=(a,b)=>({key:a+'x'+b,ans:String(a*b),val:a*b,ck:['×',a,b],html:line(`<span style="${col(0)}">${a}</span>×<span style="${col(2)}">${b}</span>`,a*b)+dots(a,b),
 why:a*b===0?'أي عدد في صفر يساوي صفرًا.':a>10||b>10||a*b>60?`${B(`${a} × ${b}`)} يعني العدد ${b} مكررًا ${a} مرات.`:`${a===1?'مجموعة واحدة':a===2?'مجموعتان':a+' مجموعات'}، في كل مجموعة ${b}.`});
const dfact=(q,b)=>({key:q*b+'/'+b,ans:String(q),val:q,ck:['÷',q*b,b],html:line(`<span style="${col(0)}">${q*b}</span>÷<span style="${col(2)}">${b}</span>`,q)+dots(b,q),why:`نفكر: ${b} في كم يساوي ${q*b}؟ ${B(`${b} × ${q} = ${q*b}`)}`});
function mulSteps(a,m){let c=0,o=[];String(a).split('').reverse().forEach((x,i,z)=>{x=+x;const s=x*m+c,last=i===z.length-1;
 o.push(`<span style="${col(i)}">${PL[i]}</span>: ${B(`${x} × ${m}${c?` + ${c}`:''} = ${s}`)}${last||s<10?'':` نكتب ${s%10} <span style="color:var(--r)">ونحمل ${Math.floor(s/10)}</span>`}`);c=Math.floor(s/10)});return o.join('<br>')}
function mult(a,b){const r=a*b,L=String(r).length,row=(n,cl='',sh=0)=>String(n).padStart(L-sh,' ').split('').map((x,i)=>`<span class="${cl}" style="${col(L-1-i)}">${x.trim()}</span>`).join('')+'<span></span>'.repeat(sh);
 const u=b%10,t=Math.floor(b/10);
 return{key:a+'x'+b,ans:String(r),val:r,ck:['×',a,b],html:`<div class="m" style="grid-template-columns:24px repeat(${L},${L>5?26:32}px)"><span></span>${row(a)}<span>×</span>${row(b)}<hr>${t?`<span></span>${row(a*u,'v')}<span class="v">+</span>${row(a*t*10,'v')}<hr>`:''}<span></span>${row(r,'v')}</div>`,
  why:t?`نضرب في الآحاد: ${B(`${a} × ${u} = ${a*u}`)}<br>نضرب في العشرات: ${B(`${a} × ${t*10} = ${a*t*10}`)}<br>نجمع: ${B(`${a*u} + ${a*t*10} = ${r}`)}`:mulSteps(a,b)}}
function ldSteps(a,b){let r=0,o=[],on=false;for(const x of String(a)){r=r*10+ +x;const q=Math.floor(r/b);if(q||on){on=true;o.push(`${B(`${r} ÷ ${b}`)} فيها ${B(q)}، والباقي ${B(`${r} − ${q*b} = ${r-q*b}`)}`)}r-=q*b}return o.join('<br>ننزل الرقم التالي: ')}
function divi(a,b){const q=Math.floor(a/b),r=a%b,an=r?`${q}<small style="font-size:.6em"> R ${r}</small>`:q;
 return{key:a+'/'+b,ans:r?`${q} والباقي ${r}`:String(q),val:q,rem:r,ck:['÷',a,b],html:line(`<span style="${col(0)}">${a}</span>÷<span style="${col(2)}">${b}</span>`,an),
  why:ldSteps(a,b)+`<br>للتأكد: ${B(`${q} × ${b}${r?` + ${r}`:''} = ${a}`)}`}}
const pow=(a,d,op,p)=>{const z=String(p).length-1,x=dec(a,d),r=op==='×'?dec(a*p,d):dec(a,d+z);
 return{key:x+op+p,ans:r,val:+r,ck:[op,a/10**d,p],html:line(`<span style="${col(0)}">${x}</span>${op}<span style="${col(2)}">${p}</span>`,r),why:`العدد ${p} فيه ${z===1?'صفر واحد':z===2?'صفران':'3 أصفار'}، فنحرك العلامة العشرية ${z===1?'خانة واحدة':z===2?'خانتين':'3 خانات'} إلى ${op==='×'?'اليمين':'اليسار'}.`}};
const dmul=(a,da,b,db)=>{const x=dec(a,da),y=dec(b,db),r=dec(a*b,da+db),k=da+db;
 return{key:x+'x'+y,ans:r,val:+r,ck:['×',a/10**da,b/10**db],html:line(`<span style="${col(0)}">${x}</span>×<span style="${col(2)}">${y}</span>`,r),why:`نضرب بدون العلامة: ${B(`${a} × ${b} = ${a*b}`)}<br>عدد الأرقام العشرية في العددين: ${k}، فنضع العلامة بعد ${k===1?'رقم واحد':k===2?'رقمين':k+' أرقام'} من اليمين: ${B(r)}`}};
const ddiv=(q,dq,b,db)=>{const a=q*b,da=dq+db,x=dec(a,da),y=dec(b,db),r=dec(q,dq);
 return{key:x+'/'+y,ans:r,val:+r,ck:['÷',a/10**da,b/10**db],html:line(`<span style="${col(0)}">${x}</span>÷<span style="${col(2)}">${y}</span>`,r),
  why:(db?`نضرب العددين في ${10**db} ليصبح المقسوم عليه عددًا صحيحًا: ${B(`${dec(a,dq)} ÷ ${b}`)}<br>`:'')+(dq?`نقسم بدون العلامة: ${B(`${a} ÷ ${b} = ${q}`)}<br>ثم نضع العلامة فوق مكانها: ${B(r)}`:ldSteps(a,b))}};
// Fractions: [whole, num, den]
function frac(op,x,y){const im=([w,n,d])=>[w*d+n,d],[a,b]=im(x),[c,d]=im(y);let n,m,o=[];
 if(x[0]||y[0])o.push(`نحول إلى كسور: ${B(`${a}/${b}`)} و ${B(`${c}/${d}`)}`);
 if(op==='+'||op==='−'){m=lcm(b,d);const p=a*m/b,q=c*m/d;n=op==='+'?p+q:p-q;if(b!==d)o.push(`نوحد المقام إلى ${m}: ${B(`${p}/${m}`)} و ${B(`${q}/${m}`)}`);o.push(`${op==='+'?'نجمع':'نطرح'} البسط فقط: ${B(`${p} ${op} ${q} = ${n}`)}`)}
 else if(op==='×'){n=a*c;m=b*d;o.push(`بسط × بسط، ومقام × مقام: ${B(`${n}/${m}`)}`)}
 else{n=a*d;m=b*c;o.push(`نقلب الكسر الثاني ونضرب: ${B(`${a}/${b} × ${d}/${c} = ${n}/${m}`)}`)}
 const g=gcd(n,m),N=n/g,M=m/g,w=Math.floor(N/M),e=N%M;if(g>1)o.push(`نبسط بالقسمة على ${g}: ${B(M===1?N:`${N}/${M}`)}`);if(w&&e)o.push(`نكتبه عددًا كسريًا: ${B(mixT(w,e,M))}`);
 return{key:x+op+y,ans:mixT(w,e,M),val:N/M,ck:[op,a/b,c/d],html:line(`<span style="${col(0)};display:flex;align-items:center;gap:4px">${mix(...x)}</span>${op}<span style="${col(2)};display:flex;align-items:center;gap:4px">${mix(...y)}</span>`,`<span style="display:inline-flex;align-items:center;gap:4px">${mix(w,e,M)}</span>`),why:o.join('<br>')}}
// ---------------------------------------------------------------- stages
const nb=(a,b)=>{let c=0,k=0;while(b||c){const s=a%10-c-b%10;c=s<0?1:0;k+=c;a=Math.floor(a/10);b=Math.floor(b/10)}return k};
const nc=(a,b)=>{let c=0,k=0;while(a||b){c=a%10+b%10+c>9?1:0;k+=c;a=Math.floor(a/10);b=Math.floor(b/10)}return k};
const z0=n=>/0/.test(String(n).slice(1,-1)||'')||n%100===0;
const S=(op,l,h,l2,h2,ok,d=0)=>r=>{for(;;){let a=r.i(l,h),b=r.i(l2,h2);if(op==='−'&&a<=b)continue;if(ok&&!ok(a,b))continue;return column(op,a,b,d)}};
const T=(...t)=>r=>fact(r.i(1,10),r.p(t)),Q=(...t)=>r=>dfact(r.i(1,10),r.p(t));
const FD=[2,3,4,5,6,8,10,12];
const F=(op,w)=>r=>{for(;;){const f=()=>{const d=r.p(FD),n=r.i(1,d-1);return gcd(n,d)>1?f():[w?r.i(1,w):0,n,d]};const x=f(),y=f(),X=x[0]+x[1]/x[2],Y=y[0]+y[1]/y[2];
 if((op==='+'||op==='−')&&(x[2]===y[2]||lcm(x[2],y[2])>40))continue;if(op==='−'&&X<=Y)continue;if((op==='×'||op==='÷')&&x[2]*y[2]>60)continue;return frac(op,x,y)}};
const STAGES={
3:{sub:[['طرح رقم من عددين بدون استلاف',S('−',12,99,1,9,(a,b)=>!nb(a,b))],['عددان من رقمين بدون استلاف',S('−',21,99,11,88,(a,b)=>!nb(a,b))],['طرح رقم مع الاستلاف',S('−',21,98,2,9,(a,b)=>nb(a,b)===1)],['عددان من رقمين مع الاستلاف',S('−',31,98,12,79,(a,b)=>nb(a,b)===1)],['3 أرقام بدون استلاف',S('−',211,999,101,888,(a,b)=>!nb(a,b))],['3 أرقام مع استلاف في الآحاد',S('−',211,998,101,889,(a,b)=>nb(a,b)===1&&a%10<b%10)],['3 أرقام مع استلاف في العشرات',S('−',211,998,101,889,(a,b)=>nb(a,b)===1&&a%10>=b%10)],['3 أرقام مع الاستلاف مرتين',S('−',311,988,112,799,(a,b)=>nb(a,b)===2&&!z0(a))],['الاستلاف من الصفر',S('−',300,909,112,799,(a,b)=>nb(a,b)===2&&Math.floor(a/10)%10===0)],['4 أرقام',S('−',2111,9888,1011,7999,(a,b)=>nb(a,b)>=1)]],
add:[['جمع رقم مع عددين بدون حمل',S('+',11,97,1,8,(a,b)=>!nc(a,b))],['عددان من رقمين بدون حمل',S('+',11,87,11,77,(a,b)=>!nc(a,b))],['جمع رقم مع الحمل',S('+',15,89,2,9,(a,b)=>nc(a,b)===1)],['عددان من رقمين مع الحمل',S('+',15,79,13,79,(a,b)=>nc(a,b)===1&&a+b<100)],['3 أرقام بدون حمل',S('+',111,777,111,777,(a,b)=>!nc(a,b))],['3 أرقام مع الحمل مرة واحدة',S('+',115,789,112,789,(a,b)=>nc(a,b)===1&&a+b<1000)],['3 أرقام مع الحمل مرتين',S('+',155,789,145,789,(a,b)=>nc(a,b)===2&&a+b<1000)],['الناتج أكبر من 1000',S('+',355,989,345,989,(a,b)=>a+b>1000&&nc(a,b)>=2)],['4 أرقام مع الحمل',S('+',1111,6888,1111,3111,(a,b)=>nc(a,b)>=1&&nc(a,b)<=2&&a+b<10000)],['4 أرقام مع الحمل أكثر من مرة',S('+',1255,6888,1255,3111,(a,b)=>nc(a,b)===3&&a+b<10000)]],
mul:[['جدول 1 و2',T(1,2)],['جدول 5 و10',T(5,10)],['جدول 3',T(3)],['جدول 4',T(4)],['جدول 6',T(6)],['جدول 7',T(7)],['جدول 8 و9',T(8,9)],['الضرب في مضاعفات 10',r=>{const a=r.i(2,9),b=r.i(2,9)*10;return{...fact(a,b),why:`نضرب بدون الصفر: ${B(`${a} × ${b/10} = ${a*b/10}`)}، ثم نضع الصفر: ${B(a*b)}`}}],['رقمان × رقم بدون حمل',r=>{for(;;){const a=r.i(11,44),b=r.i(2,4);if(a%10*b<10&&Math.floor(a/10)*b<10&&a%10)return mult(a,b)}}],['رقمان × رقم مع الحمل',r=>{for(;;){const a=r.i(13,98),b=r.i(3,9);if(a%10*b>9)return mult(a,b)}}]],
div:[['القسمة على 2',Q(2)],['القسمة على 5 و10',Q(5,10)],['القسمة على 3',Q(3)],['القسمة على 4',Q(4)],['القسمة على 6',Q(6)],['القسمة على 7',Q(7)],['القسمة على 8 و9',Q(8,9)],['القسمة على كل الجداول',Q(2,3,4,5,6,7,8,9,10)],['القسمة مع باقٍ',r=>{for(;;){const b=r.i(2,9),a=b*r.i(2,9)+r.i(1,b-1);return divi(a,b)}}],['رقمان ÷ رقم والناتج من رقمين',r=>{for(;;){const b=r.i(2,6),q=r.i(11,48);if(q*b<100)return divi(q*b,b)}}]]},
6:{sub:[['4 أرقام مع الاستلاف',S('−',3111,9888,1011,8999,(a,b)=>nb(a,b)>=2)],['5 أرقام',S('−',31111,98888,10111,89999,(a,b)=>nb(a,b)>=3)],['الاستلاف من الأصفار',r=>{for(;;){const a=r.i(3,9)*1000,b=r.i(1111,8999);if(b<a&&b%10)return column('−',a,b)}}],['6 أرقام',S('−',311111,988888,101111,899999,(a,b)=>nb(a,b)>=3)],['أعداد عشرية: رقم عشري واحد',S('−',211,998,101,899,(a,b)=>nb(a,b)>=1&&a%10&&b%10,1)],['أعداد عشرية: رقمان عشريان',S('−',2111,9988,1011,8999,(a,b)=>nb(a,b)>=2&&a%10&&b%10,2)],['عدد الأرقام العشرية مختلف',r=>{for(;;){const a=r.i(21,99)*10,b=r.i(101,899);if(a>b&&b%10&&a%100)return column('−',a,b,2)}}],['عدد صحيح − عدد عشري',r=>{for(;;){const a=r.i(3,20)*100,b=r.i(101,1899);if(a>b&&b%10)return column('−',a,b,2)}}],['كسور بمقامات مختلفة',F('−')],['أعداد كسرية',F('−',6)]],
add:[['4 أرقام مع الحمل',S('+',1555,8999,1555,8999,(a,b)=>nc(a,b)>=3)],['5 أرقام',S('+',15555,69999,11555,29999,(a,b)=>nc(a,b)>=3)],['عددان مختلفان في عدد الأرقام',S('+',15555,89999,355,9999,(a,b)=>nc(a,b)>=3)],['6 أرقام',S('+',155555,699999,115555,299999,(a,b)=>nc(a,b)>=4)],['أعداد عشرية: رقم عشري واحد',S('+',115,899,115,899,(a,b)=>nc(a,b)>=2&&a%10&&b%10,1)],['أعداد عشرية: رقمان عشريان',S('+',1155,8999,1155,8999,(a,b)=>nc(a,b)>=2&&a%10&&b%10,2)],['عدد الأرقام العشرية مختلف',r=>{for(;;){const a=r.i(21,99)*10,b=r.i(101,899);if(b%10&&a%100&&nc(a,b))return column('+',a,b,2)}}],['عدد صحيح + عدد عشري',r=>{for(;;){const a=r.i(3,60)*100,b=r.i(101,1899);if(b%10)return column('+',a,b,2)}}],['كسور بمقامات مختلفة',F('+')],['أعداد كسرية',F('+',6)]],
mul:[['رقمان × رقم',r=>mult(r.i(23,98),r.i(3,9))],['3 أرقام × رقم',r=>mult(r.i(123,989),r.i(3,9))],['4 أرقام × رقم',r=>mult(r.i(1234,9876),r.i(3,9))],['رقمان × رقمين',r=>{for(;;){const b=r.i(12,98);if(b%10)return mult(r.i(12,98),b)}}],['3 أرقام × رقمين',r=>{for(;;){const b=r.i(12,98);if(b%10)return mult(r.i(112,989),b)}}],['الضرب في 10 و100 و1000',r=>{for(;;){const a=r.i(11,9999);if(a%10)return pow(a,r.i(1,3),'×',r.p([10,100,1000]))}}],['عدد عشري × عدد صحيح',r=>{for(;;){const a=r.i(12,989);if(a%10)return dmul(a,r.i(1,2),r.i(3,9),0)}}],['عدد عشري × عدد عشري',r=>{for(;;){const a=r.i(12,98),b=r.i(2,19);if(a%10&&b%10)return dmul(a,1,b,1)}}],['كسر × كسر',F('×')],['أعداد كسرية',F('×',3)]],
div:[['3 أرقام ÷ رقم',r=>{const b=r.i(3,9);return divi(b*r.i(Math.ceil(100/b),Math.floor(999/b)),b)}],['4 أرقام ÷ رقم',r=>{const b=r.i(3,9);return divi(b*r.i(Math.ceil(1000/b),Math.floor(9999/b)),b)}],['القسمة مع باقٍ',r=>{for(;;){const a=r.i(103,999),b=r.i(3,9);if(a%b)return divi(a,b)}}],['3 أرقام ÷ رقمين',r=>{const b=r.i(11,39);return divi(b*r.i(Math.ceil(100/b),Math.floor(999/b)),b)}],['4 أرقام ÷ رقمين',r=>{const b=r.i(12,48);return divi(b*r.i(Math.ceil(1000/b),Math.floor(9999/b)),b)}],['القسمة على 10 و100 و1000',r=>{for(;;){const a=r.i(11,9999);if(a%10)return pow(a,r.i(0,1),'÷',r.p([10,100,1000]))}}],['عدد عشري ÷ عدد صحيح',r=>{for(;;){const q=r.i(12,299);if(q%10)return ddiv(q,r.i(1,2),r.i(2,9),0)}}],['عدد عشري ÷ عدد عشري',r=>{for(;;){const b=r.i(2,19),q=r.i(3,48);if(b%10&&q*b%10)return ddiv(q,0,b,1)}}],['كسر ÷ كسر',F('÷')],['أعداد كسرية',F('÷',3)]]}};
function stage(g,op,k,v=0,n=10){const f=rng(g*1e6+OPS.findIndex(o=>o[0]===op)*1e5+k*1000+v*7919+17);f.i=(a,b)=>a+Math.floor(f()*(b-a+1));f.p=a=>a[f.i(0,a.length-1)];
 const out=[],seen=new Set();for(let t=0;out.length<n&&t<4000;t++){const x=STAGES[g][op][k][1](f);if(!seen.has(x.key)){seen.add(x.key);out.push(x)}}return out}
// ---------------------------------------------------------------- page
if(typeof document!=='undefined'){
const $=i=>document.getElementById(i),gp=new URLSearchParams(location.search).get('g'),only=gp==='3'||gp==='6'?+gp:0;
const KEY='fl_sheets_v1';let mem={};try{mem=JSON.parse(localStorage.getItem(KEY))||{}}catch(e){}
const put=()=>{try{localStorage.setItem(KEY,JSON.stringify(mem))}catch(e){}};
mem.done=mem.done||{};let g=only||(mem.g===6?6:3),op=OPS.some(o=>o[0]===mem['op'+g])?mem['op'+g]:'sub',k=0,vr=0,show=false;
const count=()=>op==='ar'?ARABIC[g].length:10,id=(i=k)=>`${g}-${op}-${i+1}`;
const first=()=>{for(let i=0;i<count();i++)if(!mem.done[id(i)])return i;return 0};k=first();
const btn=c=>`<button class="tg" aria-pressed="${show}">${show?'أخفِ الإجابة':'أظهر الإجابة'}</button>`;
function draw(){mem.g=g;mem['op'+g]=op;put();document.body.dataset.op=op;
 $('ttl').textContent=only?'شيتات التمارين':'شيتات التمارين: '+NAMES[g];
 $('who').hidden=!!only;$('who').innerHTML=only?'':[3,6].map(x=>`<button data-g="${x}" class="${x===g?'on':''}" aria-pressed="${x===g}">${NAMES[x]}</button>`).join('');
 $('ops').innerHTML=OPS.map(o=>`<button data-o="${o[0]}" class="${o[0]===op?'on':''}" aria-pressed="${o[0]===op}"><b>${o[1]}</b>${o[2]}</button>`).join('');
 $('st').innerHTML=Array.from({length:count()},(_,i)=>`<button data-k="${i}" aria-label="المرحلة ${i+1}${mem.done[id(i)]?'، تمت':''}" class="${i===k?'on':''} ${mem.done[id(i)]?'dn':''}">${i+1}</button>`).join('');
 const o=OPS.find(x=>x[0]===op),ar=op==='ar',a=ar&&ARABIC[g][k];
 $('h').textContent=`المرحلة ${k+1}: ${ar?a.t:STAGES[g][op][k][0]}`;$('n').textContent=ar?a.n:`${o[2]} (${o[3]}). حل في ورقة الأول، وبعدها أظهر الإجابة وراجع.`;
 $('nw').hidden=ar;$('ps').hidden=!(a&&a.p);$('ps').textContent=a&&a.p||'';
 const it=ar?a.q.map(([q,ops,an,why])=>({html:`<div class="q">${q}</div>${ops?`<div class="op">${ops.map(x=>`<span>${x}</span>`).join('')}</div>`:''}<div><span class="an">${an}</span></div>`,why})):stage(g,op,k,vr);
 $('g').innerHTML=it.map((x,i)=>`<section class="c ${show?'s':''}"><div class="t"><b>${i+1}</b>${btn()}</div>${x.html}<div class="y a">${x.why}</div></section>`).join('');lab()}
function lab(){const c=[...document.querySelectorAll('.c')];show=c.length>0&&c.every(e=>e.classList.contains('s'));$('all').textContent=show?'أخفِ كل الإجابات':'أظهر كل الإجابات';$('all').setAttribute('aria-pressed',show);$('dn').textContent=mem.done[id()]?'✓ المرحلة تمت':'خلصت المرحلة';$('nx').hidden=k>=count()-1}
const set=(c,on)=>{c.classList.toggle('s',on);const b=c.querySelector('.tg');b.textContent=on?'أخفِ الإجابة':'أظهر الإجابة';b.setAttribute('aria-pressed',on)};
$('who').onclick=e=>{const b=e.target.closest('[data-g]');if(b){g=+b.dataset.g;op=mem['op'+g]||'sub';k=first();vr=0;show=false;draw()}};
$('ops').onclick=e=>{const b=e.target.closest('[data-o]');if(b){op=b.dataset.o;k=first();vr=0;show=false;draw()}};
const goTo=i=>{k=i;vr=0;show=false;draw()};
$('st').onclick=e=>{const b=e.target.closest('[data-k]');if(b)goTo(+b.dataset.k)};
$('g').onclick=e=>{if(e.target.closest('.tg')){const c=e.target.closest('.c');set(c,!c.classList.contains('s'));lab()}};
$('all').onclick=()=>{const on=!show;document.querySelectorAll('.c').forEach(c=>set(c,on));lab()};
$('nw').onclick=()=>{vr=1+Math.floor(Math.random()*9e4);show=false;draw()};
$('dn').onclick=()=>{if(mem.done[id()])delete mem.done[id()];else mem.done[id()]=1;draw()};
$('nx').onclick=()=>{goTo(k+1);scrollTo(0,0)};
draw()}
if(typeof module!=='undefined')module.exports={STAGES,stage};
