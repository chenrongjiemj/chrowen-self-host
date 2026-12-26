# 重新制作安装视频

套件已包含成片，搭建服务器无需安装视频工具。下面的命令在开源套件根目录运行，适用于更新界面或解说后重新生成媒体。

1. 准备 Node.js 22.12 或更新版本、支持 libx264 和 AAC 的 FFmpeg，以及中文字体。安装项目依赖后，单独安装渲染工具。

   ```sh
   npm ci
   npm install --no-save --package-lock=false playwright
   npx playwright install chromium
   ```

2. 在 `video/scenes.json` 修改分镜编号、字幕、旁白和秒数。每段时长保留一位小数。Windows 安装了普通话慧慧语音和 pywin32 时，可在本机离线生成旁白。也可自行录音，以分镜编号命名 WAV 文件，放到 `.local/oss-video/voice/`。每条录音比对应分镜短约半秒。

   ```sh
   python -m pip install pywin32
   python video/dub.py
   ```

3. 先预览分镜，再生成成片。没有旁白时跳过上一步，在这两条命令末尾加 `--no-narration`，保留字幕和提示音。预览图在 `.local/oss-video/preview.jpg`。

   ```sh
   node video/build.mjs --site --preview
   node video/build.mjs --site
   ```

渲染器在本机 5199 端口启动向导，使用无头 Chromium 采集页面状态。录制时使用文档地址、合成的公钥样本和内存剪贴板。终端操作为动画，不会安装任何服务。指定已有浏览器可设置 `CHROMIUM_PATH`。若已有向导开发服务器，可将 `WIZARD_URL` 设为对应的 `http://127.0.0.1` 地址并省略 `--site`。

完整解码通过后，渲染器覆盖 `media/setup.mp4`、`media/setup.vtt` 和 `media/poster.webp`。画面包含中文字幕，另附同时间轴的 WebVTT 字幕。修改后运行 `npm run build` 更新发行包。
