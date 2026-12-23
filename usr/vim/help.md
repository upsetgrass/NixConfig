# 零散
- `Ctrl-w w`    切换窗口
- `Ctrl-w`      仅普通模式有效；其他模式已禁用，避免插入时误删单词
- `<leader>r`   打开/关闭右侧文件大纲树
- `<leader>p`   正文中在末行行首与首行行首之间切换；项目树中用于水平分屏打开文件
- `fzf`
  - `<leader>f`   在整个 Vim 底部的全宽窗口查找项目文件(不区分大小写)
  - `<leader>g`   搜索项目文本，遵守 `.gitignore` 等忽略规则
  - `<leader>gg`  搜索所有项目文本，包括隐藏和忽略文件（跳过 `.git` 元数据）
  - `<leader>fc`  切换文件名匹配的大小写模式
- 普通模式 `<leader>cv`：复制当前文件绝对路径；终端中用 `Ctrl-Shift-v`，或退出终端输入模式后按 `p` 粘贴
- VISUAL模式 `<leader>c`：复制选中内容到系统剪贴板，可粘贴到外部程序
- `:e!`           外部修改文件后，将修改应用到vim文件中（当前vim的修改会被覆盖）
- `<leader>tt`    打开/关闭浮动终端
- `<leader>sw`    切换当前窗口自动换行（`:set wrap` / `:set nowrap`）
- `:TSContext toggle`  开关顶部上下文；各分屏按顶部正文显示外层定义或 Markdown 标题（最多三行）
- `<leader>h`     打开/关闭本帮助
- `<leader>i`     切换光标处图片预览（手动触发）
- `<leader>mm`    切换 Mermaid 图片预览（当前正文窗口内，不自动弹出）
- `<leader>mp`    打开/关闭当前 Markdown 文件的浏览器实时预览
- `<leader>mo`    打开/重新打开 Markdown 预览；也可单击 Markdown 状态栏中的预览地址
- `Ctrl+o`        回到跳转前的位置
- `:close`        关闭光标所在窗口
- `<leader>gp`    浮窗预览光标所在的变更块
- `<leader>gb`    查看当前行的提交作者、时间和提交信息
- `<leader>l`     打开/关闭当前文件的 Git blame 列表
- `:%s/[src]/[dest]/g`  将src批量替换为dest
- 注释标记 `TODO` / `FIXME` / `NOTE` / `HACK` / `WARN` / `XXX` / `BUG` 会自动高亮
# 项目树
- 窗口随终端大小按比例恢复和缩放；项目树/大纲默认各约 15%，底部 `:` 命令区默认一行
- `vim 目录路径`  以指定目录为工作区并恢复其会话；无 Git/构建标记时也不会跳到其他项目
- `<leader>e`     打开/关闭项目目录树
  - `<leader>o/p` 左右/上下分屏选中的项目目录树的文件
  - `a`           在项目目录树中，新增文件/目录
  - `r`           在项目目录树中，重命名
  - `d/D`         移到回收站（不会永久删除）
  - `I`           显示/隐藏 `.gitignore` 忽略的内容（默认显示）
  - `R`           刷新项目树
  - Git 状态：白色=干净/已忽略，蓝色=未跟踪，绿色=所有未提交变更；保存或离开/关闭终端后异步刷新，保存优先只扫描当前文件，不在树内导航时后台刷新
  - 提示 `disabling git integration` 后需重开 Vim 恢复颜色；Git 检测超时现为 30 秒

# 终端
- `:shell`     底部打开终端分屏
  - `exit`     退出底部分屏
  - `Ctrl+\,n` 保持底部分屏，切换到普通模式

# LSP
- `:LspInfo`: 查看 LSP 状态
- metal
  - 首次打开 Scala/Chisel 项目会自动导入；同时有 `build.sc` 和 `build.sbt` 时优先 Mill，并用 Bloop 建语义索引
  - `:MetalsImportBuild` 重新导入构建，让 Metals 更新项目索引
  - `:MetalsInfo` 查看当前工作区、构建工具和连接状态
  - `:MetalsRunDoctor` 检查项目导入和索引问题
  - `:MetalsSwitchBsp` Mill 项目还连 Mill BSP 时切换到 Bloop
  - `:MetalsResetWorkspace` 清除损坏的旧索引并重新导入
  - `:MetalsRestartMetals` Bloop 连接失败或导入完成后重启 Metals
  - `:MetalsLog`: 查看项目日志（`q` 关闭，`:edit!` 刷新）
  - 日志出现 `BSP ... Compilation failed` 表示项目构建定义报错，不是 Metals 未启动
- `gd` / `Ctrl-Enter`  跳到定义；多处定义列出候选，无结果只提示。全文搜索用 `<leader>g`
- `gr` / `Ctrl-Space`  查找符号引用；LSP 无结果时搜索项目文本
- `<leader>ci`         查找哪些函数/方法调用了当前函数/方法
- `<leader>co`         查看当前函数调用了哪些函数
- `:cclose`            关闭引用列表
- `Ctrl+o`             回到跳转前的位置

# 基本
- `(n)dd` : 删除n行(并存储删除内容到"vim剪切板")
- `.`     : 重复上一条命令
- `u`     : 撤回上一步操作
- `Ctrl+r`: 反撤回上一步操作
- `(n)yy` : 复制n行到vim剪切板
- `(n)p`  : 粘贴n次
- `:n`    : 移动到n行
- `:+-n`  : 向上向下移动n行
- `@:`    : 重复Ex命令(`:`)
