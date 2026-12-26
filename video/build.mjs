// SPDX-License-Identifier: AGPL-3.0-only
// Rebuild against a local copy of the real setup wizard. No server installation.
import {spawn,spawnSync} from 'node:child_process'
import {once} from 'node:events'
import {copyFileSync,existsSync,mkdirSync,readFileSync,writeFileSync} from 'node:fs'
import {resolve} from 'node:path'
import {fileURLToPath,pathToFileURL} from 'node:url'
import {createStage} from './render.mjs'

const src=fileURLToPath(new URL('.',import.meta.url))
const dest=resolve(src,'../media')
const cache=resolve('.local/oss-video')
const temp=file=>resolve(cache,file)
mkdirSync(cache,{recursive:true})
const scenes=JSON.parse(readFileSync(resolve(src,'scenes.json'),'utf8'))
const {chromium}=await import('playwright').catch(()=>{
  if(!process.env.PLAYWRIGHT_ENTRY)throw new Error('Install Playwright or set PLAYWRIGHT_ENTRY.')
  return import(pathToFileURL(resolve(process.env.PLAYWRIGHT_ENTRY)).href)
})
const origin=new URL(process.env.WIZARD_URL || 'http://127.0.0.1:5198/self-host')
if(origin.hostname!=='127.0.0.1' || origin.protocol!=='http:') throw new Error('Only a local HTTP wizard is accepted.')
const ip='203.0.113.10'
const key=Buffer.from(Array.from({length:32},(_,i)=>i)).toString('base64')
const line=['CHROWEN2',ip,key].join('|')
const preview=process.argv.includes('--preview')
const silent=process.argv.includes('--no-narration')
const fps=20, rate=44100
const total=scenes.reduce((sum,row)=>sum+Math.round(row[3]*fps),0)
const timestamp=seconds=>new Date(Math.round(seconds*1000)).toISOString().slice(11,23)

async function capture(browser) {
  const context=await browser.newContext({viewport:{width:1220,height:1850},deviceScaleFactor:1.75,
    locale:'zh-CN',colorScheme:'light',reducedMotion:'reduce',serviceWorkers:'block'})
  await context.route('**/*',route=>new URL(route.request().url()).origin===origin.origin?route.continue():route.abort())
  await context.route('**/api/**',route=>route.abort())
  await context.routeWebSocket('**/*',socket=>socket.close())
  const page=await context.newPage()
  page.setDefaultTimeout(7500)
  // Do not write to the user's clipboard, even on a machine with a GUI.
  await page.addInitScript(()=>Object.defineProperty(navigator,'clipboard',{
    value:{writeText:async text=>{window.copied=text}},
  }))
  await page.goto(origin.href,{waitUntil:'domcontentloaded'})
  await page.addStyleTag({content:'*{transition:none!important;animation:none!important;caret-color:transparent!important}'})
  await page.locator('#server-ip').fill(ip)
  await page.evaluate(()=>document.fonts.ready)
  const shots={}
  async function snap(name,target,from,to,box='.flow'){
    await page.evaluate(()=>window.scrollTo(0,0))
    const bounds=selector=>page.locator(selector).first().boundingBox()
    const frame=await bounds(box),top=await bounds(from),bottom=await bounds(to),focus=await bounds(target)
    const x=Math.round(frame.x+4),y=Math.round(top.y-14)
    const width=Math.round(frame.width-8),height=Math.round(bottom.y+bottom.height-y+16)
    const png=await page.screenshot({clip:{x,y,width,height},animations:'disabled'})
    shots[name]={src:'data:image/png;base64,'+png.toString('base64'),w:width,h:height,focus:[focus.x-x,focus.y-y,focus.width,focus.height]}
  }
  await snap('address','.address','.steps','.terminal')
  const ufw=page.locator('.toggle').filter({hasText:'UFW'}).locator('input')
  if(await ufw.isChecked())throw new Error('The walkthrough requires UFW to be opt-in.')
  await snap('copy','#copy-command','label[for=server-ip]','#copy-command')
  await page.locator('#copy-command').click()
  await snap('copyDone','#copy-command','label[for=server-ip]','#copy-command')
  const command=await page.evaluate(()=>window.copied)
  if(!command?.includes('--ip '+ip))throw new Error('Installer copy check failed')
  await page.setViewportSize({width:765,height:2300})
  await page.locator('#firewall-guide summary').click()
  await snap('guide','#firewall-guide summary','.side h3','#firewall-guide','.side')
  await page.setViewportSize({width:1220,height:1850})
  await page.locator('#next-client').click()
  await page.locator('#server-profile').fill(line)
  await snap('profile','#server-profile','.steps','#profile-hint')
  // Keep the documentation-only QR from being imported into an actual client.
  await page.addStyleTag({content:'.client .qr{position:relative}.client .qr::after{content:"示例 · 请勿扫码";position:absolute;left:0;right:0;top:24%;height:36%;display:grid;place-items:center;background:#18233e;color:#fff;font-size:14px;font-weight:600}'})
  await snap('export','#copy-profile','label[for=server-profile]','.client')
  await page.locator('#copy-profile').click()
  if(!await page.evaluate(c=>window.copied&&window.copied!==c,command)) throw new Error('Profile copy check failed')
  await snap('exportDone','#copy-profile','label[for=server-profile]','.client')
  for(const platform of ['desktop','mobile']){
    const bytes=readFileSync(resolve(src,platform+'-ready.png'))
    shots[platform]={src:'data:image/png;base64,'+bytes.toString('base64')}
  }
  await context.close()
  return {shots,scenes,command,line}
}

function ffmpeg(...args) {
  const r=spawnSync('ffmpeg',['-hide_banner','-loglevel','error','-y',...args],{maxBuffer:4*1024*1024})
  if(r.status!==0) throw r.error || new Error(r.stderr.toString())
  return r.stdout
}
function prepareSound() {
  const sound=new Float32Array(total*rate/fps)
  function chime(at,hz,level=.032){
    for(let i=0;i<.4*rate;i++){
      const t=i/rate
      sound[at+i]+=level*Math.sin(Math.PI*2*hz*t)*Math.min(1,t*150)*Math.exp(-13*t)
    }
  }
  let start=0,subtitles='WEBVTT\n\n'
  for(const [id,caption,,duration] of scenes){
    const at=Math.round(start*rate)
    subtitles+=timestamp(start)+' --> '+timestamp(start+duration-.03)+'\n'+caption+'\n\n'
    if(!silent){
      const wav=temp('voice/'+id+'.wav')
      const bytes=ffmpeg('-i',wav,'-af','atempo=1.06','-ac','1','-ar',String(rate),'-f','f32le','pipe:1')
      const speech=new Float32Array(bytes.buffer,bytes.byteOffset,bytes.byteLength/4)
      if(speech.length/rate>duration-.15) throw new Error('Narration is too long for '+id)
      const level=Math.sqrt(speech.reduce((acc,s)=>acc+s*s,0)/speech.length)
      const gain=Math.min(4,.115/level)
      for(let i=0;i<speech.length;i++) sound[at+Math.round(.13*rate)+i]=.935*Math.tanh(gain*speech[i])
    }
    if(['title','address','firewall','result','connect'].includes(id)){
      chime(at,587.33)
      chime(at+.1*rate,880,.021)
    }
    if(['copy','export'].includes(id))chime(at+.8*rate,1174.66,.024)
    if(id==='permission') {
      chime(at+Math.round((duration-.56)*rate),659.25)
      chime(at+Math.round((duration-.42)*rate),987.77)
    }
    start+=duration
  }
  writeFileSync(temp('guide.f32'),Buffer.from(sound.buffer))
  writeFileSync(temp('setup.vtt'),subtitles)
}

async function render(browser) {
  const data=await capture(browser)
  const stage=await browser.newPage()
  await stage.evaluate(createStage,data)
  async function image(i,t,poster=false){
    const b64=await stage.evaluate(args=>window.drawTutorial(...args),[i,t,poster])
    return Buffer.from(b64,'base64')
  }
  writeFileSync(temp('poster.webp'),await image(0,2.5,true))
  for(let i=0;i<scenes.length;i++){
    writeFileSync(temp('scene-'+String(i).padStart(2,'0')+'.jpg'),await image(i,2.8))
  }
  ffmpeg('-i',temp('scene-%02d.jpg'),'-vf','scale=560:-1,tile=2x8','-frames:v','1','-q:v','3',temp('preview.jpg'))
  prepareSound()
  if(preview)return
  const proc=spawn('ffmpeg',['-hide_banner','-loglevel','error','-y','-f','image2pipe','-framerate',String(fps),
    '-vcodec','mjpeg','-i','pipe:0','-f','f32le','-ar',String(rate),'-ac','1','-i',temp('guide.f32'),
    '-c:v','libx264','-preset','medium','-threads','6','-crf','16','-vf','scale=out_color_matrix=bt709:out_range=tv,format=yuv420p',
    '-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:a','aac','-b:a','112k',
    '-movflags','+faststart',temp('setup.mp4')],{stdio:['pipe','ignore','inherit']})
  const finish=once(proc,'close')
  try {
    for(const [i,[id,,,duration]] of scenes.entries()){
      let frame
      const animate={title:4,shell:3.5,approve:3.6,result:2}[id]??1.55
      for(let j=0;j<Math.round(duration*fps);j++){
        if(j/fps<animate || j%4===0)frame=await image(i,j/fps)
        if(!proc.stdin.write(frame)) await once(proc.stdin,'drain')
      }
      console.log(i+1,'/',scenes.length,id)
    }
  } finally {proc.stdin.end()}
  const [code]=await finish
  if(code!==0) throw new Error('Encoding failed')
  ffmpeg('-xerror','-i',temp('setup.mp4'),'-f','null','-')
  mkdirSync(dest,{recursive:true})
  for(const name of ['setup.mp4','poster.webp','setup.vtt'])copyFileSync(temp(name),resolve(dest,name))
}
const browser=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM_PATH||undefined})
let site
try{
  if(process.argv.includes('--site')){
    const {createServer}=await import('vite')
    // The standalone source archive needs only its own Vue component, styles and installer.
    const options=existsSync('admin-web/vite.config.ts')&&!process.argv.includes('--standalone')
      ? {configFile:'admin-web/vite.config.ts'}
      : {configFile:false,root:resolve(src,'..'),plugins:[
          (await import('@vitejs/plugin-vue')).default(),
          (await import('../assets.mjs')).default(true),
          {name:'local-recording',configureServer(server){
            server.middlewares.use('/self-host',(req,res)=>{
              res.setHeader('Content-Type','text/html; charset=utf-8')
              res.end(`<!DOCTYPE html><html lang="zh-CN"><head><meta charset="utf-8"></head>
                <body><div id="app"></div><script type="module" src="/site/start.ts"></script></body></html>`)
            })
          }},
        ]}
    site=await createServer({...options,cacheDir:temp('vite'),
      server:{host:'127.0.0.1',strictPort:true,port:5199,hmr:false}})
    await site.listen()
    origin.port='5199'
  }
  await render(browser)
}finally{
  await browser.close()
  await site?.close()
}
