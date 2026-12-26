// SPDX-License-Identifier: AGPL-3.0-only
// A local loopback walkthrough. All coordinates are relative to a 1600 × 900 stage.
export async function createStage({ shots, scenes, command, line }) {
  const c = document.createElement('canvas')
  c.width = 1600; c.height = 900
  document.body.style = 'margin:0'; document.body.append(c)
  const g = c.getContext('2d', { alpha: false, willReadFrequently: true })
  g.imageSmoothingQuality = 'high'
  for (const shot of Object.values(shots)) {
    shot.image = new Image()
    shot.image.src = shot.src
    await shot.image.decode()
  }
  const W = 1600, H = 900
  const ink = '#121f42', blue = '#4361ee', muted = '#53617e'
  const soft = '#e8eeff', white = '#fff', border = '#d9e2f2'
  const face = '"Segoe UI","Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC",sans-serif'
  const code = '"Consolas","SFMono-Regular",monospace'
  const clamp = x => Math.max(0, Math.min(1, x))
  const ease = x => 1 - (1 - clamp(x)) ** 3
  function rect(x, y, w, h, r, fill, stroke, width = 1) {
    g.beginPath(); g.roundRect(x, y, w, h, r)
    if (fill) { g.fillStyle = fill; g.fill() }
    if (stroke) { g.strokeStyle = stroke; g.lineWidth = width; g.stroke() }
  }
  function dot(x, y, r, fill) {
    g.fillStyle = fill; g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2); g.fill()
  }
  function text(str, x, y, size, color = ink, weight = 400, align = 'left', family = face) {
    g.font = weight + ' ' + size + 'px ' + family
    g.textAlign = align; g.textBaseline = 'middle'; g.fillStyle = color
    g.fillText(str, x, y)
  }
  function mono(str, x, y, size, color, weight = 600, align = 'left') {
    text(str, x, y, size, color, weight, align, code)
  }
  function segment(points, stroke, width = 2) {
    g.beginPath(); g.moveTo(...points[0])
    for (const p of points.slice(1)) g.lineTo(...p)
    g.strokeStyle = stroke; g.lineWidth = width; g.lineCap = g.lineJoin = 'round'; g.stroke()
  }
  function panel(x, y, w, h, r = 28, fill = white) {
    g.save(); g.shadowColor = '#28488718'; g.shadowBlur = 42; g.shadowOffsetY = 18
    rect(x, y, w, h, r, fill); g.restore()
    rect(x, y, w, h, r, null, border, 1.5)
  }
  function mark(x,y) {
    rect(x+15,y+15,26,21,7,null,'#6955e9',5)
    rect(x,y,26,21,7,null,blue,5)
  }
  function cursor(x,y,dt) {
    if (dt < 0) return
    g.save(); g.translate(x+58*(1-ease(dt/.63)),y+48*(1-ease(dt/.63)))
    g.globalAlpha = ease(dt/.33)
    const a = clamp((dt-.62)/.72)
    dot(0,0,26,'#4361ee24')
    if (a > 0 && a < 1) {
      g.save(); g.globalAlpha = 1-a
      g.beginPath(); g.arc(0,0,18+a*34,0,Math.PI*2); g.strokeStyle=blue;g.lineWidth=3;g.stroke()
      g.restore()
    }
    g.beginPath(); g.moveTo(0,0);g.lineTo(31,22);g.lineTo(17,24);g.lineTo(11,38);g.closePath()
    g.fillStyle = '#163692';g.fill();g.strokeStyle = white;g.lineWidth = 3; g.stroke()
    g.restore()
  }
  function tick(x,y,size=1) {
    dot(x,y,21*size,'#d7f7ed')
    segment([[x-9*size,y],[x-3*size,y+6*size],[x+10*size,y-8*size]],'#087d62',4*size)
  }
  function device(x,y,kind) {
    g.save();g.translate(x,y)
    if (kind===1) {
      for (const d of [-26,26]) {
        rect(-61,d-21,122,42,10,soft,blue,4)
        dot(-41,d,5,blue);segment([[-22,d],[35,d]],blue,4)
      }
    } else {
      rect(-62,-48,124,81,11,soft,blue,4)
      if (kind===0) {
        segment([[0,34],[0,48]],blue,5);segment([[-30,49],[30,49]],blue,5)
        mark(-20,-25)
      } else {
        rect(-75,40,150,10,5,blue)
        segment([[-16,8],[14,-22]],blue,5);segment([[-5,-22],[14,-22],[14,-3]],blue,5)
      }
    }
    g.restore()
  }
  function topology(t) {
    const items = ['控制端','自建服务器','被控端']
    for (let n=0;n<2;n++) {
      const x = 832+n*282
      segment([[x,391],[x+129,391]],'#b7c6ff',3)
      dot(x+129*((t*.65+n*.32)%1),391,7,blue)
    }
    items.forEach((title,n)=>{
      const x=756+n*282, a=ease((t-n*.13)/.6)
      g.save();g.globalAlpha=a;g.translate(0,(1-a)*18)
      device(x,391,n)
      text(title,x,504,27,ink,600,'center');g.restore()
    })
    rect(725,575,617,55,27,'#f1f5ff')
    text('RustDesk OSS   /   信令与中继',1034,603,23,'#3952bf',600,'center')
  }
  function shotCard(name,t) {
    const data=t>=.8 && shots[name+'Done'] ? shots[name+'Done'] : shots[name]
    const x=600,y=184,w=904,h=527,pad=12
    panel(x,y,w,h,24)
    if (!data) { text('等待本地网页截图',x+w/2,y+h/2,26,muted,500,'center'); return }
    const s=Math.min((w-2*pad)/data.w,(h-2*pad)/data.h)
    const left=x+(w-data.w*s)/2,top=y+(h-data.h*s)/2
    g.save()
    g.beginPath();g.roundRect(left,top,data.w*s,data.h*s,16);g.clip()
    g.drawImage(data.image,left,top,data.w*s,data.h*s)
    g.restore()
    if(!data.focus) return
    const [x0,y0,bw,bh]=data.focus.map(a=>a*s)
    g.save();g.globalAlpha=ease(t/.5)*.94
    rect(left+x0-5,top+y0-5,bw+10,bh+10,12,'#4361ee08',blue,3)
    g.restore()
    cursor(left+x0+bw*.84,top+y0+bh*.69,t-.13)
  }
  function terminal(name,t) {
    const x=590, y=210, w=920, h=457
    panel(x,y,w,h,22,'#10203e')
    text('云服务器终端',x+38,y+43,25,'#e4ebff',600)
    rect(x+w-172,y+21,139,44,22,'#283b61')
    text('操作示例',x+w-102,y+43,22,'#d3e0ff',500,'center')
    segment([[x+1,y+83],[x+w-1,y+83]],'#324461',1.5)
    const rows = command.split('\n')
    const show = ['$ ' + rows[0], rows[1], '…', ...rows.at(-2).match(/.{1,62}/g), rows.at(-1)]
    if (name==='shell') {
      const entered=t>.83
      show.forEach((row,i)=>mono(entered ? row : (i===0?'$':''),x+40,y+139+i*34,22,'#d8ebff',500))
      rect(x+38,y+354,218,58,11,'#1d365e')
      text('命令中段已省略',x+147,y+383,23,'#e6efff',500,'center')
      rect(x+274,y+354,172,58,11,t>2.7?blue:'#20395d')
      mono('Enter',x+360,y+384,25,white,600,'center')
      cursor(x+401,y+392,t-1.95)
    } else if (name==='approve') {
      text('确认在本机发布以上 4 个端口并安装？',x+42,y+159,31,white,600)
      text('输入 YES 继续',x+42,y+228,27,'#bed1f8')
      const value='YES'.slice(0,Math.floor(clamp((t-1.0)/.78)*3))
      mono('>  '+value,x+40,y+317,39,'#9cf1cf')
      if(t<3.42 && t%.8<.51) rect(x+110+value.length*21,y+296,3,39,0,white)
      rect(x+41,y+369,785,2,1,'#2c4065')
      text('未勾选 UFW 时不修改任何规则。云安全组需要手动配置。',x+42,y+399,22,'#bdcdeb')
    } else {
      text('辰远 2.0 自托管服务已就绪',x+42,y+146,28,'#a1f3d7',600)
      rect(x+32,y+196,856,65,7,'#264bb7')
      mono(line,x+43,y+230,20,white,500)
      segment([[x+46,y+283],[x+46,y+299],[x+883,y+299],[x+883,y+283]],'#8cacf9',2)
      text('从开头复制到末尾，保留最后的等号',x+460,y+354,26,'#cadbfe',500,'center')
      cursor(x+866,y+226,t-.53)
    }
  }
  function ports(name,t) {
    const x=610, y=177,w=878
    panel(x,y,w,526)
    text('协议',x+54,y+57,23,muted,500)
    text('入站端口',x+268,y+57,23,muted,500)
    text('用途',x+577,y+57,23,muted,500)
    const list=[['TCP','21115','网络类型测试'],['TCP','21116','建立连接'],['TCP','21117','中继传输'],['UDP','21116','注册与心跳']]
    list.forEach(([type,num,role],i)=>{
      const p=y+140+i*100, high=name==='rules' && num==='21116'
      if (high) rect(x+25,p-42,w-50,84,13,'#edf2ff')
      else segment([[x+40,p-50],[x+w-40,p-50]],border,1.5)
      rect(x+52,p-23,98,46,10,type==='TCP'?soft:'#e0f6f0')
      mono(type,x+101,p+1,26,type==='TCP'?'#3454cd':'#07765f',700,'center')
      mono(num,x+267,p+1,37,high?blue:ink,700)
      text(role,x+577,p,25,ink,500)
      if (high) tick(x+437,p,.82*ease((t-i*.21)/.45))
    })
  }
  function instructions(name,t) {
    const data={
      prepare:[['系统版本','Ubuntu 22.04 / 24.04 或 Debian 12'],['服务器','公网 IPv4 和 root 或 sudo 权限'],['安装前','阻止公网访问 TCP 21118、21119']],
      connect:[['01','确认两端状态都为“就绪”'],['02','在控制端输入对方的设备 ID'],['03','点“远程桌面”，等待对方授权']],
      permission:[['有人在场','被控端核对连接者，再选择接受'],['密码访问','使用被控端提供的设备访问密码'],['结束协助','任一端均可主动断开连接']],
    }[name]
    const x=600, y=191, w=899
    data.forEach(([a,b],i)=>{
      const p=y+i*179, f=ease((t-.06-i*.13)/.45)
      g.save();g.globalAlpha=f;g.translate(0,17*(1-f))
      panel(x,p,w,143,23)
      const warning=name==='prepare' && i===2
      rect(x+29,p+36,200,71,16,warning?'#fff2d9':'#edf2ff')
      text(a,x+129,p+72,26,warning?'#995709':'#3555d5',650,'center')
      text(b,x+264,p+72,29,ink,550)
      g.restore()
    })
  }
  const labels=['准备','安装服务','检查端口','导入配置','发起连接']
  const layout={
    title: [0,'辰远自托管','搭建自己的','远程服务器','适用于自托管开源版，','与辰远账号版相互独立。'],
    prepare: [0,'准备工作','先确认','服务器环境','检查 WebSocket 端口，','IPv4、IPv6 均应阻止公网访问。'],
    address: [1,'填写服务器地址','输入公网 IP','生成命令','这里使用文档示例地址。','请换成你自己的服务器 IP。'],
    copy: [1,'复制安装命令','一键复制','完整命令','仅在 UFW 已启用且默认拒绝','入站时，才可勾选添加规则。'],
    shell: [1,'服务器端操作','在云服务器','运行命令','打开云控制台的远程终端，','或用 SSH 登录服务器。'],
    approve: [1,'确认安装','核对内容','输入 YES','确认 TCP 21118、21119','已禁止公网访问，再继续安装。'],
    firewall: [2,'入站规则','两处防火墙','都要检查','手动配置云安全组，','再核对主机防火墙规则。'],
    rules: [2,'容易遗漏的规则','同一个端口','两种协议','21116 需要分别添加','TCP 和 UDP 入站规则。'],
    guide: [2,'防火墙指南','保留 SSH','管理通道','请按需添加规则，','核对允许连接的来源地址。'],
    result: [3,'复制配置行','复制蓝色','选中的整行','这行包含服务器 IP 和公钥。','请勿复制或分享私钥。'],
    profile: [3,'回到网页','粘贴整行','转换配置','进入“配置客户端”，','粘贴终端里的完整配置行。'],
    export: [3,'复制客户端配置','复制转换后','的新配置','请使用自己生成的配置。','两台设备需要导入同一份。'],
    clients: [3,'使用辰远自托管','两端分别','导入配置','可以直接粘贴服务器输出的整行。','手机也可扫描向导中的配置码。'],
    connect: [4,'开始连接','输入对方的','设备 ID','连接时使用设备 ID。','服务器 IP 仅用于前面的配置。'],
    permission: [4,'由被控端授权','核对身份','再允许访问','只与信任的人建立连接。','不要分享你的账号登录密码。']
  }
  const b=document.createElement('canvas')
  b.width=W;b.height=H
  const bg=b.getContext('2d')
  bg.fillStyle='#f7f9ff';bg.fillRect(0,0,W,H)
  const grd=bg.createRadialGradient(1302,260,10,1302,260,780)
  grd.addColorStop(0,'#e5ecff');grd.addColorStop(1,'#f7f9ff')
  bg.fillStyle=grd;bg.fillRect(0,0,W,H)
  for (let x=564;x<=W;x+=25) for (let y=132;y<755;y+=25) {
    bg.fillStyle='#9cb0de40';bg.fillRect(x,y,1.8,1.8)
  }
  function frame(index,t,poster=false) {
    g.drawImage(b,0,0)
    const [id,caption,_,duration]=scenes[index]
    const [active,tag,a,big,d,e]=layout[id]
    mark(87,54);text('辰远',143,74,31,ink,700)
    segment([[232,57],[232,90]],'#d0dbed',2)
    text('自托管',257,74,25,muted,550)
    rect(356,53,83,42,21,'#e6ecff');mono('2.0',398,75,24,blue,700,'center')
    if (!poster) labels.forEach((txt,i)=>{
      const x=723+i*160
      const labelWidth=txt.length*23
      text(txt,x,74,23,active===i?blue:active>i?'#35506e':muted,active===i?650:450)
      if(active===i) rect(x,98,labelWidth,4,2,blue)
      if (i<labels.length-1) segment([[x+117,69],[x+123,75],[x+117,81]],'#a0adc5',2)
    })
    else text('从安装到首次远控',1508,74,26,muted,550,'right')
    const f=ease(t/.42)
    g.save();g.globalAlpha=f;g.translate(0,(1-f)*15)
    text(tag,91,242,25,'#3454d1',650)
    rect(90,273,51,5,3,blue)
    text(a,85,361,66,ink,750)
    text(big,85,452,66,blue,750)
    text(d,90,568,26,muted,450)
    text(e,90,612,26,muted,450)
    g.restore()
    g.save();g.globalAlpha=ease(t/.34);g.translate(0,12*(1-f))
    if(id==='title'){ panel(590,176,903,521);topology(t) }
    else if(id==='clients'){
      // Actual Flutter widget captures with the same documentation profile.
      const android=ease((t-3.75)/.45)
      const views=[
        [shots.desktop,476,56,1008,1128,610,159,504,564,'Windows',1-android],
        [shots.mobile,28,305,724,1078,1144,171,362,539,'Android',android]
      ]
      for(const [shot,sx,sy,sw,sh,x,y,w,h,label,selected] of views){
        text(label,x+w/2,136,21,selected>.5?blue:muted,650,'center')
        panel(x,y,w,h,23)
        g.drawImage(shot.image,sx,sy,sw,sh,x,y,w,h)
        if(selected>0){
          g.save();g.globalAlpha=selected
          rect(x-3,y-3,w+6,h+6,26,null,blue,3)
          g.restore()
        }
      }
    }
    else if(['prepare','connect','permission'].includes(id)) instructions(id,t)
    else if(['address','copy','guide','profile','export'].includes(id)) shotCard(id,t)
    else if(['shell','approve','result'].includes(id)) terminal(id,t)
    else ports(id,t)
    g.restore()
    if(!poster) {
      text(caption,800,807,32,ink,550,'center')
      const start = scenes.slice(0,index).reduce((tot,v)=>tot+v[3],0)
      const total = scenes.reduce((tot,v)=>tot+v[3],0)
      rect(90,865,1420,5,3,'#dee5f7')
      rect(90,865,Math.max(5,1420*(start+Math.min(duration,t))/total),5,3,blue)
    } else {
      rect(90,751,420,68,34,blue)
      g.fillStyle=white;g.beginPath();g.moveTo(121,775);g.lineTo(121,796);g.lineTo(139,785);g.closePath();g.fill()
      text('安装服务   /   配置网络   /   连接',163,786,23,white,600)
    }
    return c.toDataURL(poster?'image/webp':'image/jpeg',poster?.96:.94).split(',')[1]
  }
  window.drawTutorial = frame
}
