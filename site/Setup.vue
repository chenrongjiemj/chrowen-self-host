<script setup lang="ts">
import {computed,ref,watch,nextTick,onUnmounted} from 'vue';
import {ArrowRight,ArrowUpRight,Check,Copy,Download,FileCode2,Globe2,LockKeyhole,MonitorSmartphone,Play,Server,ShieldCheck,Terminal,X} from 'lucide-vue-next';
import {QrcodeSvg} from 'qrcode.vue';
import {parseProfile,isServerIp,prepareWindowsCopy,windowsClient} from '../client/profile.js';
import NativeClients from './NativeClients.vue';
import {createCommand} from './command.js';

defineOptions({inheritAttrs:false});
declare const __SETUP_DATA__:{version:string;script:string;sha:string;media:string;standalone:boolean;archive:string;video:boolean;clients:{os:'windows'|'android';url:string;sha256:string;size:number}[]};
const data=__SETUP_DATA__;
const scriptUrl=data.standalone?'./install.sh':data.media+'install.sh';
const step=ref(new URLSearchParams(location.search).get('step')==='client'?1:0),ip=ref(''),line=ref(''),copied=ref(''),inline=ref(false),error=ref('');
const modal=ref<HTMLDialogElement>(),mode=ref(''),manual=ref(''),video=ref<HTMLVideoElement>(),saving=ref(false);
const allowUfw=ref(false);
const canToggle=location.protocol==='https:';
const valid=computed(()=>isServerIp(ip.value));
const short=computed(()=>!data.standalone && location.protocol==='https:'&&!inline.value);
const command=computed(()=>createCommand(ip.value,{...data,allowUfw:allowUfw.value},short.value?location.origin:''));
const result=computed(()=>{
  try{return {profile:parseProfile(line.value,ip.value||undefined)};}
  catch(e){return {reason:(e as Error).message};}
});
const profile=computed(()=>result.value.profile);
const check='sudo /opt/chrowen-self-host/install.sh --check';
let timer:number|undefined;
let revision=0;
watch([step,ip,line,inline,allowUfw],()=>{revision++;copied.value='';error.value='';manual.value='';});
onUnmounted(()=>{revision++;clearTimeout(timer);});
async function show(which:string){
  mode.value=which;await nextTick();modal.value?.showModal();
}
function go(index:number){
  step.value=index;
  nextTick(()=>document.getElementById(index?'server-profile':'server-ip')?.focus());
}
async function copy(value:string,id:string){
  if(!value)return;
  const rev=revision;
  try{
    await navigator.clipboard.writeText(value);
    if(rev!==revision)return;
    copied.value=id;clearTimeout(timer);timer=window.setTimeout(()=>copied.value='',2600);
  }catch{
    if(rev!==revision)return;
    manual.value=value;await show('copy');
    document.querySelector<HTMLTextAreaElement>('#manual-copy')?.select();
  }
}
async function saveExe(e:Event){
  const input=e.target as HTMLInputElement;
  const file=input.files?.[0],current=profile.value;
  if(!file||!current||saving.value)return;
  error.value='';saving.value=true;
  try{
    const saved=await prepareWindowsCopy(file,current);
    if(current!==profile.value||step.value!==1)return;
    const link=document.createElement('a');
    link.href=URL.createObjectURL(saved);link.download=saved.name;link.click();
    setTimeout(()=>URL.revokeObjectURL(link.href),60000);
  }catch(e){error.value=(e as Error).message;}
  finally{input.value='';saving.value=false;}
}
</script>

<template>
<main class="setup">
 <div class="frame">
  <header>
   <div>
    <div class="kicker"><Server :size="15"/> 辰远自托管 <span>2.0</span></div>
    <h1>搭建自己的远程服务器</h1>
    <p>用一台 Linux 服务器，连接你的电脑和手机。两端使用辰远自托管，导入同一份配置即可连接。</p>
   </div>
   <div v-if="data.archive" class="package"><a class="action outline" :href="data.archive" download><Download :size="16"/>下载离线部署套件</a><a :href="data.archive+'.sha256'" class="checksum" download>SHA-256 校验文件</a></div>
  </header>
  <div class="columns" :class="{configuring:step===1}">
   <NativeClients v-if="data.clients.length" :packages="data.clients" :version="data.version"/>
   <section class="box flow">
    <div class="steps">
     <button v-for="(name,i) in ['安装服务端','配置客户端']" :id="i?'next-client':'next-server'" :key="name" :aria-current="step===i?'step':undefined" @click="go(i)"><b>{{i+1}}</b>{{name}}</button>
    </div>
    <div v-if="step===0" class="pane">
     <label for="server-ip">服务器 IPv4 地址</label>
     <div class="address"><Globe2 :size="19"/><input id="server-ip" v-model.trim="ip" inputmode="decimal" autocomplete="off" spellcheck="false" placeholder="例如 203.0.113.10" :aria-invalid="!!ip&&!valid" aria-describedby="ip-hint"/><Check v-if="valid" :size="19" class="good"/></div>
     <p id="ip-hint" :class="{bad:ip&&!valid}">{{ip&&!valid?'请填写有效的 IPv4 地址，不带协议、端口或空格。':'跨网络连接请填公网 IP。仅在内网使用时，可以填写两端都能访问的内网 IP。'}}</p>
     <div class="terminal">
      <div><Terminal :size="17"/> Linux · Bash <button v-if="data.script" @click="show('script')">查看安装脚本 <ArrowUpRight :size="14"/></button></div>
      <code><span>$</span> {{valid?'sudo bash install.sh --ip '+ip+(allowUfw?' --allow-ufw':''):'填入 IP 后生成安装命令'}}</code>
      <small>执行预览 · {{short?'复制内容含下载与校验步骤':'复制内容含完整脚本与校验步骤'}}</small>
     </div>
     <label v-if="!data.standalone" v-show="data.media.startsWith('/')&&data.script&&canToggle" class="toggle"><input v-model="inline" type="checkbox"/>改用内嵌命令（服务器无法下载脚本时）</label>
     <label class="toggle"><input v-model="allowUfw" type="checkbox"/>同时添加 UFW 入站规则（可选）</label>
     <p v-if="allowUfw" class="ufw-tip">首次安装成功后，对所有来源放行 TCP 21115–21117 和 UDP 21116。仅适用于已启用且默认拒绝入站的 UFW。云安全组仍需手动设置。</p>
     <button id="copy-command" class="action primary" :disabled="!command" @click="copy(command,'command')"><Check v-if="copied==='command'" :size="18"/><Copy v-else :size="17"/>{{copied==='command'?'已复制，去服务器终端粘贴':'复制安装命令'}}</button>
     <ol>
      <li>用 SSH 登录服务器，粘贴整段命令并回车。核对端口和安装内容，输入 <code>YES</code> 确认。</li>
      <li>安装成功后，复制以 <code>CHROWEN2|</code> 开头的整行配置，粘贴到两端的辰远自托管，或进入下一步生成手机配置码。</li>
     </ol>
     <button class="link" @click="go(1)">已安装，配置客户端 <ArrowRight :size="16"/></button>
    </div>
    <div v-else class="pane">
     <label for="server-profile">粘贴服务器输出的配置行</label>
     <textarea id="server-profile" v-model.trim="line" rows="3" autocomplete="off" spellcheck="false" placeholder="CHROWEN2|服务器 IP|公钥" aria-describedby="profile-hint"></textarea>
     <p id="profile-hint" :class="{bad:line&&!profile}">{{line&&!profile?result.reason:'只需公钥。请勿粘贴私钥、SSH 密码或设备访问密码。'}}</p>
     <div v-if="profile" class="client">
      <div><b class="good"><Check :size="16"/> 已识别服务器</b><code>ID　 {{profile.host}}</code><code>中继 {{profile.relay}}</code>
       <button id="copy-profile" class="action primary" @click="copy(profile.config,'profile')"><Check v-if="copied==='profile'" :size="17"/><Copy v-else :size="17"/>{{copied==='profile'?'已复制客户端配置':'复制客户端配置'}}</button>
      </div>
      <button class="qr" @click="show('qr')"><QrcodeSvg :value="profile.qrText" :size="126" :margin="4" level="M"/>放大手机配置码</button>
     </div>
     <details v-else><summary>找不到配置行？</summary><p>在同一台服务器运行以下命令查看服务状态和公钥。</p><pre>{{check}}</pre></details>
     <h2><MonitorSmartphone :size="19"/>连接第一台设备</h2>
     <ol>
      <li>打开辰远自托管，直接粘贴终端里的整行配置，也可以使用上方的「复制客户端配置」。Android 可点「扫码导入」扫描上方二维码。</li>
      <li>核对 IP 和公钥后，点「保存并继续」。这只会设置服务器，远控仍需对方授权。</li>
      <li>两端就绪后，输入对方设备 ID 发起连接。请对方在电脑上确认，或输入对方提供的设备访问密码。</li>
     </ol>
     <details><summary>使用其他兼容客户端</summary>
     <ol>
      <li>两端都安装 <a class="link" href="https://github.com/rustdesk/rustdesk/releases/latest" target="_blank" rel="noopener noreferrer">RustDesk 开源客户端 <ArrowUpRight :size="14"/></a>。辰远账号版使用独立服务。已有 RustDesk 配置请先导出备份，切换服务器可能退出旧账号。</li>
      <li>电脑打开「设置 → 网络 → ID/中继服务器」，从剪贴板导入并保存。手机可在「设置 → ID/中继服务器」导入，或用应用内扫码功能。</li>
      <li>等两端显示就绪，输入对方设备 ID，发起连接。由对方同意，或输入对方提供的设备访问密码。</li>
     </ol>
     <details v-if="profile"><summary>RustDesk Windows x64 免填配置</summary>
      <p>下载 <a class="link" :href="windowsClient.url" rel="external noreferrer">官方 {{windowsClient.version}} EXE</a> 后在这里选中它。浏览器会在本地核对 SHA-256，再另存一份带服务器配置文件名的原版客户端。请保留完整文件名，退出已运行的客户端后再打开。</p>
      <input type="file" accept=".exe" aria-label="选择原版 EXE" :disabled="saving" @change="saveExe"/>
      <p v-if="error" role="alert" class="bad">{{error}}</p>
     </details>
     </details>
    </div>
   </section>
   <aside>

    <button v-if="data.video" class="watch" @click="show('video')"><span><Play :size="19" fill="currentColor"/></span><strong>跟着视频搭建<small>从准备服务器到首次连接</small></strong>
     <svg viewBox="0 0 112 90" width="112" fill="none" aria-hidden="true"><g transform="rotate(-12 56 45)" stroke="#fff"><rect x="10" y="11" width="82" height="55" rx="7" opacity=".45"/><path d="M10 24H92M17 18h3m3 0h3m3 0h3"/><rect x="30" y="33" width="74" height="47" rx="6" fill="#506be7"/><path d="m40 47 6 5-6 5m12 0h13" stroke-width="2.4"/><circle cx="92" cy="69" r="3" fill="#abf7cd" stroke="none"/></g></svg>
    </button>
    <section class="box side">
     <h2><ShieldCheck :size="20"/>服务器准备</h2>
     <p>建议使用全新的 Ubuntu 22.04 / 24.04 或 Debian 12，支持 x86_64 和 ARM64，需 root 或 sudo 权限。</p>
     <h3>入站端口</h3>
     <div class="port"><b>TCP</b><code>21115 – 21117</code><small>识别、信令、中继</small></div>
     <div class="port"><b>UDP</b><code>21116</code><small>注册、打洞</small></div>
     <details id="firewall-guide">
      <summary>如何设置防火墙？</summary>
      <p>在云控制台找到实例的「安全组」或「防火墙」，添加上方两条入站规则。来源优先填允许连接的客户端网段。保留管理用 SSH 规则。</p>
      <p>检查主机防火墙。若 UFW 已启用且入站默认拒绝，可按下方示例对所有来源开放这四项。仅内网使用请限制来源。</p>
      <pre>sudo ufw status verbose
sudo ufw allow 21115:21117/tcp
sudo ufw allow 21116/udp</pre>
      <p>同时检查 IPv6。服务会额外监听 WebSocket 端口 TCP 21118、21119，请确保外部无法访问。未勾选 UFW 选项时不会修改任何规则。请勿关闭防火墙或开放全部端口。</p>
      <a href="https://documentation.ubuntu.com/server/how-to/security/firewalls/" target="_blank" rel="noopener noreferrer" class="link">Ubuntu 防火墙指南 <ArrowUpRight :size="14"/></a>
     </details>
    </section>
    <details class="box trouble">
     <summary>无法从 GitHub 下载？</summary>
     <p>在能访问 GitHub 的电脑下载对应的 <a class="link" href="https://github.com/rustdesk/rustdesk-server/releases/tag/1.1.16" target="_blank" rel="noopener noreferrer">官方服务端 ZIP</a>（amd64 或 arm64v8）。将原始 ZIP 和<a class="link" :href="scriptUrl" download>安装脚本</a>传到服务器同一目录，保留 ZIP 内容，改名为 server.zip。</p>
     <pre>sudo bash install.sh --ip {{valid?ip:'你的服务器IPv4'}} --archive ./server.zip</pre>
     <p>仍会核对安装包校验值。缺少系统依赖时需要能访问 apt 软件源。</p>
    </details>
    <div class="privacy"><LockKeyhole :size="15"/> IP 和配置仅在当前页面处理，不会提交给辰远。</div>
   </aside>
  </div>
  <div class="credits"><FileCode2 :size="16"/> AGPL-3.0 · 辰远自托管 {{data.version}} <a href="https://github.com/chenrongjiemj/chrowen-self-host" rel="noopener noreferrer" target="_blank">查看开源项目 <ArrowUpRight :size="13"/></a> <a href="https://github.com/rustdesk/rustdesk-server" rel="noopener noreferrer" target="_blank">基于 RustDesk Server OSS <ArrowUpRight :size="13"/></a></div>
 </div>
 <dialog ref="modal" :class="{cinema:mode==='video'}" @click.self="modal?.close()" @close="video?.pause();mode=''">
  <div class="sheet">
   <div class="top"><h2>{{({script:'安装脚本',qr:'用辰远自托管扫码导入',copy:'全选并手动复制',video:'自托管安装教程'} as Record<string,string>)[mode]}}</h2><button aria-label="关闭" @click="modal?.close()"><X :size="20"/></button></div>
   <template v-if="mode==='script'"><a class="link" :href="scriptUrl" download>保存 install.sh <Download :size="16"/></a><p>SHA-256 <code>{{data.sha}}</code></p><pre>{{data.script}}</pre></template>
   <textarea v-if="mode==='copy'" id="manual-copy" :value="manual" readonly rows="9"></textarea>
   <QrcodeSvg v-if="mode==='qr'&&profile" class="zoom" :value="profile.qrText" :size="340" :margin="4" level="M"/>
   <video v-if="mode==='video'" ref="video" :src="data.media+'setup.mp4'" :poster="data.media+'poster.webp'" autoplay controls playsinline><track kind="subtitles" srclang="zh" label="中文" :src="data.media+'setup.vtt'"/></video>
  </div>
 </dialog>
 <div role="status" class="announce">{{copied?'已复制到剪贴板':''}}</div>
</main>
</template>
<style scoped src="./setup.css"></style>
