// SPDX-License-Identifier: AGPL-3.0-only
import {build} from 'vite';
import vue from '@vitejs/plugin-vue';
import {zipSync} from 'fflate';
import {createHash} from 'node:crypto';
import {copyFileSync,lstatSync,readFileSync,writeFileSync,existsSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {resolve} from 'node:path';
import setupAssets,{version} from './assets.mjs';

const root=fileURLToPath(new URL('.',import.meta.url));
const target=resolve(root,'dist');
const archive='chrowen-self-host-'+version+'.zip';
await build({
  root,configFile:false,publicDir:false,envFile:false,
  define:{'process.env.NODE_ENV':'"production"' },
  plugins:[vue(),setupAssets(true)],
  build:{outDir:target,emptyOutDir:true,lib:{
    entry:resolve(root,'site/start.ts'),formats:['iife'],name:'ChrowenSelfHost',
    fileName:()=>'setup.js',cssFileName:'setup'
  }}
});
for(const name of ['index.html','mark.svg'])copyFileSync(resolve(root,'site',name),resolve(target,name));

// Deliberate allowlist. Never bundle the parent workspace, .git, private
// settings, test scratch space or a local dependency tree.
const sources=[
  'README.md','LICENSE','THIRD_PARTY.md','SECURITY.md','.gitignore','.gitattributes',
  'package.json','package-lock.json','tsconfig.json','assets.mjs','build.mjs','install.sh',
  'client/profile.js','client/profile.d.ts','client/profile.test.mjs','client/README.md',
  'site/index.html','site/mark.svg','site/start.ts','site/Setup.vue','site/NativeClients.vue','native/packages.json','site/setup.css',
  'site/command.js','site/command.d.ts','site/base.css','site/tokens.css',
  'tests/installer.test.mjs','tests/command.test.mjs',
  'video/desktop-ready.png','video/mobile-ready.png','video/dub.py','video/build.mjs','video/render.mjs','video/scenes.json',
  'media/dashboard.png','media/dashboard-mobile.png','media/setup.mp4','media/setup.vtt','media/poster.webp','.github/workflows/check.yml'
];
if(existsSync(resolve(root,'video/README.md')))sources.push('video/README.md');
const files={};
function include(base,name){
  const path=resolve(base,name);
  if(!lstatSync(path).isFile())throw new Error('Not a regular file: '+name);
  const bytes=readFileSync(path);
  files[name]=[/\.(mp4|webp|png)$/.test(name)?bytes:Buffer.from(bytes.toString('utf8').replaceAll('\r\n','\n')),
    {mtime:new Date(2026,0,1),level:/\.(mp4|webp|png)$/.test(name)?0:6}];
}
for(const name of sources)include(root,name);
if(!readFileSync(resolve(target,'install.sh')).equals(files['install.sh'][0])){
  throw new Error('Published installation script and archive differ');
}
if(readFileSync(resolve(target,'setup.js'),'utf8').includes('process.env.NODE_ENV')){
  throw new Error('The offline build contains a Node-only global');
}
for(const name of ['index.html','mark.svg','setup.css','setup.js'])include(target,name);
const payload=zipSync(files);
writeFileSync(resolve(target,archive),payload);
const checksum=createHash('sha256').update(payload).digest('hex')+'  '+archive+'\n';
writeFileSync(resolve(target,archive+'.sha256'),checksum);
console.log(checksum);
