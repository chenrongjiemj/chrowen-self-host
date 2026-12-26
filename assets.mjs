import {readFileSync,existsSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {resolve} from 'node:path';

const base=fileURLToPath(new URL('.',import.meta.url));
export default function setupAssets(standalone=false){
  const file=resolve(base,'install.sh');
  const script=existsSync(file)?readFileSync(file,'utf8').replaceAll('\r\n','\n').trimEnd()+'\n':'';
  const sha=createHash('sha256').update(script).digest('hex');
  const assets=new Map([['install.sh',script]]);
  for(const name of ['setup.mp4','setup.vtt','poster.webp']){
    const path=resolve(base,'media',name);
    if(existsSync(path))assets.set(name,readFileSync(path));
  }
  const prefix=standalone?'media/':'media/self-host/';
  const bundle='chrowen-self-host-2.0.0.zip';
  const downloads=[bundle,bundle+'.sha256'];
  return {
    name:'chrowen-setup-assets',
    config:()=>({define:{__SETUP_DATA__:JSON.stringify({script,sha,standalone,
      media:standalone?'./media/':'/media/self-host/',video:assets.has('setup.mp4'),
      archive:standalone?'':'/media/self-host/'+bundle})}}),
    configureServer(server){
      server.middlewares.use((req,res,next)=>{
        const path=(req.url||'').split('?')[0];
        if(!path.startsWith('/'+prefix))return next();
        const name=path.slice(prefix.length+1);
        const data=downloads.includes(name)&&existsSync(resolve(base,'dist',name))?readFileSync(resolve(base,'dist',name)):assets.get(name);
        if(!data)return next();
        res.setHeader('Content-Type',({'setup.mp4':'video/mp4','setup.vtt':'text/vtt','poster.webp':'image/webp',[bundle]:'application/zip'})[name]||'text/plain');
        res.end(data);
      });
    },
    generateBundle(){
      if(!script||!assets.has('setup.mp4')||!assets.has('setup.vtt')||!assets.has('poster.webp'))this.error('Missing install.sh or required tutorial media');
      for(const [name,source] of assets){
        const fileName=standalone&&name==='install.sh'?name:prefix+name;
        this.emitFile({type:'asset',fileName,source});
      }
      if(!standalone)for(const name of downloads){
        this.emitFile({type:'asset',fileName:prefix+name,source:readFileSync(resolve(base,'dist',name))});
      }
    }
  };
}
