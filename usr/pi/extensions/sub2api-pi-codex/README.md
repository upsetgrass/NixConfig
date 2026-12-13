# 本站 PI Codex 组件

下载包已绑定你在本站密钥页选中的密钥。推荐使用最新稳定版 PI；前一稳定版允许使用并提示升级，更旧版本按提示升级后使用。

1. 解压 ZIP，保留整个 `sub2api-pi-codex` 文件夹。
2. 执行 `pi install /完整路径/sub2api-pi-codex`。Windows 示例：`pi install "C:\你的目录\sub2api-pi-codex"`。
3. 启动 PI（已打开则执行 `/reload`），用 `/model` 选择 `sub2api-codex` 下的模型，直接开始使用。

不需要验证码、网页授权或 `/login`。组件自动连接本站并续期。下载包中的 `site-key.json` 包含你选中的本站密钥，请勿分享整个下载包或文件夹。停用、删除或更换密钥会使旧配置失效；切换密钥时在本站选择新密钥，重新下载并替换原组件文件夹，然后 `/reload`。

组件复用 PI 原生 Codex 协议，保留工具、WebSocket 续传和 SSE 回退。请求只发往本站 https://i.ai901.top；模型权限和计费以所选密钥对应分组为准。请保留已安装的文件夹，不要移动或删除。卸载：`pi remove /完整路径/sub2api-pi-codex`。
