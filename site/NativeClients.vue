<script setup lang="ts">
import {computed,ref} from 'vue';
import {QrcodeSvg} from 'qrcode.vue';
import {ArrowUpRight,Download,Monitor,QrCode,Smartphone} from 'lucide-vue-next';
const props=defineProps<{version:string;packages: {os:'windows'|'android';url:string;size:number;sha256:string}[]}>();
const desktop=computed(()=>props.packages.filter(p=>p.os==='windows'));
const selected=ref(0);
const shown=computed(()=>props.packages.filter(p=>p.os!=='windows'||p===desktop.value[selected.value]));
const source=computed(()=>'https://github.com/chenrongjiemj/chrowen-self-host/tree/clients-'+props.version+'/native');
const label={
  windows:{icon:Monitor,name:'Windows',type:'x64 · 便携 ZIP'},
  android:{icon:Smartphone,name:'Android',type:'ARM64 · APK'}
};
const expanded=ref(false);
const apkLink=computed(()=>{
  const apk=props.packages.find(p=>p.os==='android');
  if(!apk)return '';
  const url=new URL(apk.url,window.location.href);
  return url.protocol==='https:'?url.href:'';
});
</script>
<template>
<section class="native-clients">
  <div class="identity">
   <svg viewBox="0 0 64 64" width="33" height="33" fill="none" stroke-width="7" aria-hidden="true">
     <rect x="22" y="29" width="36" height="29" rx="9" stroke="#6652E8"/>
     <rect x="6" y="8" width="37" height="32" rx="9" stroke="#4361EE"/>
   </svg>
   <h2>辰远自托管</h2><span>{{version}} 测试版</span>
  </div>
  <label v-if="desktop.length>1">Windows 版本
    <select v-model="selected">
      <option v-for="(item,i) in desktop" :key="item.url" :value="i">{{item.url.endsWith('.exe')?'EXE 安装版':'ZIP 便携版'}}</option>
    </select>
  </label>
  <div class="platforms">
   <a v-for="pkg in shown" :key="pkg.os" :href="pkg.url" rel="external noreferrer" download>
    <component :is="label[pkg.os].icon" :size="21" aria-hidden="true"/>
    <span>{{label[pkg.os].name}}<small>{{pkg.url.endsWith('.exe')?'x64 · 安装 EXE':label[pkg.os].type}} · {{(pkg.size/1048576).toFixed(1)}} MB</small></span>
    <Download :size="17" aria-hidden="true"/>
   </a>
  </div>
  <p>{{desktop[selected]?.url.endsWith('.exe')?'安装在当前 Windows 用户下。':'ZIP 请完整解压后打开 ChrowenSelfHost.exe。'}}Android 用于操控电脑。两端无需登录辰远账号。</p>
  <details v-if="apkLink" class="phone-install">
    <summary><QrCode :size="16" aria-hidden="true"/>手机扫码下载 APK</summary>
    <div class="phone-link">
      <QrcodeSvg :value="apkLink" :size="176" :margin="4" level="M" role="img" aria-label="Android 安装包下载二维码"/>
      <p>用手机相机扫码下载。安装后，在「配置客户端」扫描服务器配置码。</p>
    </div>
  </details>
  <div class="actions">
    <button type="button" :aria-expanded="expanded" @click="expanded=!expanded">{{expanded?'收起校验信息':'签名与 SHA-256'}}</button>
    <a :href="source" target="_blank" rel="noreferrer">客户端源码 <ArrowUpRight :size="14"/></a>
  </div>
  <div v-if="expanded" class="hashes">
    <p>Windows 未进行代码签名。Android 使用独立测试签名。请核对所选版本的 SHA-256。</p>
    <p v-for="pkg in shown" :key="pkg.os">{{label[pkg.os].name}}<code>{{pkg.sha256}}</code></p>
  </div>
</section>
</template>
<style scoped>
.native-clients{padding:21px 22px;border:1px solid var(--line);border-radius:16px;background:var(--surface);min-width:0}
.identity,.platforms a,.actions,.actions a{display:flex;align-items:center;gap:10px}
.identity h2{font-size:17px;font-weight:700;letter-spacing:-.02em;margin:0}
.identity span{margin-left:auto;color:var(--accent-text);font-weight:600;background:var(--soft);font-size:12px;padding:2px 7px;border-radius:6px}
label{display:flex;align-items:center;justify-content:space-between;font-size:13px;color:var(--sub);margin:16px 0 10px;gap:8px}
select{background-color:var(--surface);color:var(--ink);font:inherit;border:1px solid var(--line);border-radius:7px;padding:6px 9px;cursor:pointer}
.platforms{display:grid;gap:8px;margin:11px 0}
.platforms a{padding:10px 13px;border:1px solid var(--line);border-radius:10px;text-decoration:none;color:var(--accent-text);transition:background .16s,border-color .16s}
.platforms span{flex:1;color:var(--ink);font:600 15px/1.5 var(--font-ui)}
.platforms small{display:block;color:var(--sub);font:400 12px/1.7 var(--font-ui)}
.platforms a:hover,.platforms a:focus-visible{background:var(--soft);border-color:var(--accent)}
.platforms a:active{transform:scale(.99)}
.native-clients p{font-size:13px;color:var(--sub);line-height:1.75;margin:8px 0;overflow-wrap:anywhere}
.actions{margin-top:12px;justify-content:space-between;flex-wrap:wrap}
.actions button,.actions a{color:var(--accent-text);font-size:13px;gap:4px;font-weight:600}
.actions :is(button,a):hover{text-decoration:underline;text-underline-offset:3px}
.phone-install{margin:11px 0;font-size:13px;border-block:1px solid var(--line)}
.phone-install summary{display:flex;align-items:center;gap:7px;cursor:pointer;padding:10px 0;color:var(--accent-text);font-weight:600;list-style:none}
.phone-install summary::-webkit-details-marker{display:none}
.phone-install summary::after{content:"+";margin-left:auto;font-size:16px}
.phone-install[open] summary::after{content:"−"}
.phone-link{display:flex;align-items:center;gap:10px;flex-wrap:wrap;padding-bottom:12px}
.phone-link svg{background:white;border-radius:8px}
.phone-link p{flex:1 1 105px}
@media(max-width:650px){.phone-install{display:none}}
.hashes{border-top:1px solid var(--line);margin-top:12px}
.hashes code{display:block;color:var(--ink);font:12px/1.7 var(--font-mono);user-select:all}
@media(max-width:390px){.native-clients{padding:14px}.identity{gap:6px}.identity h2{font-size:16px}}
</style>
