import {readFileSync,existsSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {resolve} from 'node:path';

const base=fileURLToPath(new URL('.',import.meta.url));
export const {version}=JSON.parse(readFileSync(resolve(base,'package.json'),'utf8'));
if(!/^\d+\.\d+\.\d+$/.test(version))throw new Error('Invalid kit version');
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
  const bundle='chrowen-self-host-'+version+'.zip';
  const downloads=[bundle,bundle+'.sha256'];
  const upstream='https://github.com/chenrongjiemj/chrowen-self-host/releases/download/clients-'+version+'/';
  const mirror=standalone?'':process.env.CHROWEN_CLIENT_MIRROR;
  const seen=new Set();
  const clients=JSON.parse(readFileSync(resolve(base,'native/packages.json'),'utf8')).map(({os,name,sha256,size})=>{
    const extension=name.split('.').at(-1);
    if(!name.includes('-'+version+'-')||!['windows','android'].includes(os)||seen.has(extension)||!/^[a-zA-Z0-9_-][a-zA-Z0-9_.-]*$/.test(name)
      ||!(os==='windows'?['zip','exe']:['apk']).includes(extension)||!Number.isSafeInteger(size)||size<1||!/^[a-f0-9]{64}$/.test(sha256))throw new Error('Invalid client package');
    seen.add(extension);
    if(mirror){
      const data=readFileSync(resolve(mirror,name));
      if(data.length!==size||createHash('sha256').update(data).digest('hex')!==sha256)throw new Error('Unexpected client package '+name);
      assets.set('clients/'+name,data);
    }
    return {os,sha256,size,url:(mirror?'/media/self-host/clients/':upstream)+name};
  });
  if(seen.size!==3)throw new Error('Expected Windows EXE, portable ZIP and Android APK');
  return {
    name:'chrowen-setup-assets',
    config:()=>({define:{__SETUP_DATA__:JSON.stringify({script,sha,standalone,clients,version,
      media:standalone?'./media/':'/media/self-host/',video:assets.has('setup.mp4'),
      archive:standalone?'':'/media/self-host/clients/'+bundle})}}),
    configureServer(server){
      server.middlewares.use((req,res,next)=>{
        const path=(req.url||'').split('?')[0];
        if(!path.startsWith('/'+prefix))return next();
        const name=path.slice(prefix.length+1);
        const data=downloads.some(file=>'clients/'+file===name)&&existsSync(resolve(base,'dist',name.slice(8)))?readFileSync(resolve(base,'dist',name.slice(8))):assets.get(name);
        if(!data)return next();
        res.setHeader('Content-Type',({'setup.mp4':'video/mp4','setup.vtt':'text/vtt','poster.webp':'image/webp',['clients/'+bundle]:'application/zip'})[name]||'text/plain');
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
        this.emitFile({type:'asset',fileName:prefix+'clients/'+name,source:readFileSync(resolve(base,'dist',name))});
      }
    }
  };
}
