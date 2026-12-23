# 独立 Neovim 环境

当前配置通过 Home Manager 安装。修改 `usr/vim/init.lua`、`usr/vim/lua/nixconfig/`、`usr/vim/default.nix` 或插件列表后，需要执行一次 `hms`，重新构建并切换全局 `vim`。正常运行：

```bash
vim 文件名
```

这个 `vim` 是 Nix 构建的 Neovim。它使用临时的 XDG 配置与状态目录，不读取外部 Vim/Neovim 配置；退出后这些临时目录会清理。专用数据目录 `~/.local/share/nvim-nix/` 与下载缓存 `~/.cache/nvim-nix/` 会保留，使 Bloop 后台进程及项目 `.bsp` 中的构建工具路径在下次启动时仍有效。打开 Markdown 预览时，只有浏览器子进程临时恢复桌面 XDG 应用关联；Neovim 自身仍使用隔离目录。`<leader>` 默认为空格键。

## 快捷键

| 按键 | 用途 |
| --- | --- |
| `<leader>e` | 打开/关闭项目目录树 |
| `<leader>r` | 打开/关闭右侧文件大纲树 |
| `<leader>p` | 在末行行首与首行行首之间切换；项目树中仍用于水平分屏打开文件 |
| `Ctrl-w w` | 切换目录、正文、大纲 |
| `<leader>f` | 在整个 Vim 底部的全宽窗口中用 fzf 查找项目文件 |
| `<leader>g` | 搜索项目文本，遵守 `.gitignore` 等忽略规则 |
| `<leader>gg` | 搜索所有项目文本，包括隐藏和忽略文件（跳过 `.git` 元数据） |
| `<leader>fc` | 切换 fzf 文件名匹配的大小写模式 |
| `<leader>tt` | 打开/关闭浮动终端 |
| `<leader>sw` | 切换当前窗口的自动换行（`wrap`） |
| `:shell` | 打开交互式终端分屏；在 shell 中输入 `exit` 返回 |
| 终端内 `Ctrl-]` | 返回外层 Neovim 普通模式；再按 `<leader>tt` 关闭终端 |
| `<leader>h` | 打开/关闭 `~/work/NixConfig/usr/vim/help.md` 帮助浮窗 |
| `<leader>mp` | 打开/关闭当前 Markdown 文件的浏览器实时预览 |
| 普通模式 `<leader>cv` | 复制当前文件绝对路径到系统剪贴板和 Vim 默认寄存器 |
| Visual 模式 `<leader>c` | 复制选中内容到系统剪贴板，可粘贴到外部程序 |
| 注释中的 `TODO` / `FIXME` / `NOTE` / `HACK` / `WARN` / `XXX` / `BUG` | 自动高亮；不同类别使用不同颜色 |
| `<leader>l` | 打开/关闭当前文件的 Git blame 列表 |
| `gd` / `Ctrl-Enter` | 跳转到定义 |
| `gr` / `Ctrl-Space` | 查找引用（包括调用位置） |
| `<leader>ci` / `<leader>co` | 查看谁调用当前函数 / 当前函数调用谁（需要服务器支持） |
| `Ctrl-o` | 跳转后返回之前的位置 |
| 项目树 `a` | 新增文件或目录（目录名以 `/` 结尾） |
| 项目树 `<leader>o` | 左右分屏打开选中文件（垂直分屏） |
| 项目树 `<leader>p` | 上下分屏打开选中文件（水平分屏） |
| 项目树 `r` | 重命名选中文件或目录 |
| 项目树 `d` / `D` / `Delete` | 确认后移到系统回收站，不永久删除 |

`Ctrl-w` 只在普通模式中保留为窗口命令前缀。插入、可视、选择、操作等待、命令行和终端输入模式中的 `Ctrl-w` 均已禁用，因此插入模式下误按不会再删除前一个单词。需要切换窗口时先按 `Esc` 回到普通模式，再使用 `Ctrl-w w` 或 `Ctrl-w h/j/k/l`；终端输入模式先按 `Ctrl-]`（或 `Ctrl-\` 后按 `Ctrl-n`）回到普通模式。

## 配置文件分工

- `default.nix`：插件、语言工具与 `vim` 包装命令。
- `init.lua`：基础设置、外观、文件树、大纲、搜索和快捷键入口。
- `lua/nixconfig/lsp.lua`：补全、语言服务器和 Metals/Mill 接入。
- `lua/nixconfig/session.lua`：项目会话的保存与恢复。
- `lua/nixconfig/layout.lua`：窗口比例的保存、兼容旧会话及终端缩放。

Lua 模块由 `init.lua` 加载，项目会话路径保持不变。

## 项目目录树

状态栏右侧的 `行号,列号` 按字符计数：一个中文或英文字符都算一列，不使用字节列号或屏幕显示宽度。
正文文件路径显示在窗口顶部，底部保留行列号和阅读进度；项目树和终端的名称仍显示在底部。

`nvim-treesitter-context` 在每个正文分屏的路径栏下，固定显示已滚出视野的外层定义或 Markdown 标题，最多三行。以窗口顶部可见的正文为准，不跟随光标。显示内容取决于该语言的 Tree-sitter 解析器和上下文规则。用 `:TSContext toggle` 临时开关。

目录名现在会追加 `/`，与文件仅靠颜色区分的问题因此也得到改善。树内：`Enter` 打开文件，`a` 新增文件或目录，`r` 重命名，`d` 或 `D` 移到回收站，`?` 查看完整帮助。

项目树默认显示被 `.gitignore` 忽略的文件和目录，例如 `build/`。在项目树中按大写 `I` 可临时切换显示/隐藏 Git 忽略内容，按 `R` 手动刷新。

项目树只使用三类 Git 状态颜色：白色表示干净或被 `.gitignore` 忽略，蓝色表示未跟踪，绿色表示任意尚未提交的已跟踪变更（修改、暂存、重命名、删除或冲突）。普通目录也保持白色，不再使用主题默认的青色；文件夹会继承内部文件状态。树中不会额外显示 `?`、`M`、`S` 等文字标记。Git 操作后项目树会在保存文件、离开终端或关闭终端时异步刷新，按 `R` 仍可手动刷新；保存时优先只扫描刚保存的文件，避免大型仓库的完整 `git status` 阻塞写入、窗口切换或命令行操作。重新聚焦 Neovim、在项目树中移动或停顿都不会触发后台重载，避免选中节点自行跳动。

大型项目的 Git 状态检测超时设为 30 秒，保留子模块内部变更检测。已关闭文件系统后台监听，避免编译产物和索引更新反复触发 Git 检测；保存文件、离开或关闭终端时合并异步刷新，在树内导航和重新聚焦时不刷新。若旧编辑器提示 `disabling git integration`，请退出并重新打开 Vim；插件关闭集成后，仅按 `R` 不会恢复。恢复项目会话并打开目录树时也会重新应用 Git 高亮。

删除使用 `gio trash`，不是永久删除；树内的 `d`、`D`、`Delete` 和批量书签删除 `bd` 都已改成回收站操作，并保留确认提示。恢复文件请在桌面回收站中选择“还原”；nvim-tree 没有文件系统操作的编辑器级撤销栈。普通文本编辑仍可用 `u`/`Ctrl-r` 撤销和重做。

从树中打开文件后，可按 `<leader>ef` 直接回到树，也可使用标准窗口切换 `Ctrl-w h`。再次按 `<leader>e` 则会关闭树。

## fzf 大小写

同时查看多个文件：先在正文打开一个文件，再用 `<leader>ef` 回到项目树，选中另一个文件，按 `<leader>o` 左右分屏或 `<leader>p` 上下分屏打开。用 `Ctrl-w w` 轮流切换窗口，或 `Ctrl-w h/j/k/l` 按方向切换；`:close` 关闭当前分屏，`:q` 仍会退出整个 Neovim。在项目树内 `<leader>o` 用于分屏，在正文内仍用于切换大纲焦点。

默认忽略大小写：输入 `readme` 可以匹配 `README.md`。按 `<leader>fc` 可切换文件名选择器的匹配模式；状态栏会提示当前模式。项目文本搜索默认也忽略大小写。

## 文件大纲、类和方法

大纲侧栏通过 `<leader>r` 打开或关闭，位于右侧；项目文件树通过 `<leader>e` 打开或关闭，位于左侧。正文居中。大纲优先使用 LSP 的文档符号，因此能显示类、接口、结构体、枚举、方法、函数、字段等层级；没有可用 LSP 时，会使用 Treesitter provider 从语法树中提取结构。Markdown 使用标题层级作为大纲。

`<leader>o` 只切换已打开的大纲与正文的焦点；`<leader>of` 和 `<leader>oc` 可以直接聚焦指定区域。在大纲中按 `Enter` 跳到符号。大纲图标使用 `[C]`、`[f]` 等纯文本类型标记，避免终端字体缺少 Nerd Font 时出现乱码。默认只展开前两层，`Tab` 可展开/折叠当前节点。

在任意窗格输入 `:q` 或 `:qw` 都会退出整个 Neovim，而不必逐个关闭两侧树。`:q` 遇到未保存文件会阻止退出；`:qw` 会先保存所有已修改文件。`:q!` 和 `:qw!` 可强制退出。

Scala 已加入 Treesitter parser 和专用的 `nvim-metals` 客户端。即使项目没有成功导入，右侧大纲也会通过 Treesitter 显示 `trait`、`object`、`class`、`def` 等结构；进入 Scala 项目后，Metals 才能进一步提供跨文件类关系、定义跳转和引用查找。第一次启动 Metals 可能需要下载项目依赖。

大纲展示的是**当前文件内**的符号层级，不是整个项目的继承关系图。查跨文件父类或调用点请用 `Ctrl-Enter` / `Ctrl-Space`；`:LspInfo` 可确认 Metals 是否已连接。

当前还加入了 Go、Java、C#、PHP、Ruby、Scala、Zig、TSX 等常见语言的 Treesitter parser，并启用了 Go 的 `gopls`。

## 语法高亮语言

`indent-blankline.nvim` 自动显示缩进虚线，每层宽度跟随文件的缩进设置，空行也会显示引导线。Markdown、文本、YAML 等自然语言或配置文件默认使用两个空格；Scala、C/C++、Lua、Python、Rust、Go、Java、JavaScript/TypeScript、Shell、Nix、Verilog/SystemVerilog 等编程语言使用四个空格。Makefile 是特殊例外：按 `Tab` 会插入 GNU Make 命令所要求的真实 Tab 字符，并按标准宽度 8 显示，避免 `missing separator` / `缺失分隔符`。项目树、大纲和终端不显示缩进引导线。`:IBLDisable` 临时关闭，`:IBLEnable` 重新开启。

已启用 OneDark `darker` 主题和 Treesitter 高亮：Markdown、C、C++、Makefile、Python、Scala/Chisel、JSON、Lua、Verilog/SystemVerilog，以及 Go、Java、C#、PHP、Ruby、Rust、TypeScript/TSX、Nix、YAML、TOML、HTML、CSS 等。`.cc/.cxx/.hpp/.hxx` 等按 C++ 解析，`.scala/.sbt/.sc`（包括 `build.sbt` 和 `build.sc`）按 Scala 解析，Chisel 源码因此使用 Scala 高亮；`Makefile`、`GNUmakefile`、`*makefile*` 和 `.mk/.mak` 使用 Makefile 高亮，recipe 内的 shell 命令还可使用 Bash parser。`.v/.sv/.svh` 按 SystemVerilog 解析。Treesitter 不可用时会回退到 Neovim 内置 syntax。

Scala/Chisel、C/C++、Lua、Makefile 和 Nix 使用高对比语法分类：普通关键字（如 `val`）为粉色，类型关键字（如 `class`/`trait`）为紫色，类型名为青色，函数/调用为黄色，成员字段为蓝色，字符串为绿色，数字/常量为橙色，注释为灰色。

如果某个文件没有高亮，可用 `:set filetype?` 查看文件类型，再用 `:TSInstallInfo`（本配置 parser 已由 Nix 固定安装）或 `:Inspect` 检查 Treesitter 状态。

## 大纲标记含义

右侧大纲中的方括号是符号类型，不是错误信息：`[C]` 类（Class），`[I]` 接口（Interface），`[S]` 结构体（Struct），`[E]` 枚举（Enum），`[m]` 方法（Method），`[f]` 函数（Function），`[c]` 构造函数（Constructor），`[v]` 变量/字段（Variable/Field），`[k]` 常量（Constant），`[p]` 属性（Property），`[M]` 模块（Module），`[T]` 类型别名（TypeAlias）。前面的 `>`/`v` 表示折叠状态，`|` 和 `+` 是层级引导线。

## 项目恢复

退出时会按项目根目录保存一个独立状态文件，下一次从该项目启动时恢复：上次显示的代码窗口数量、左右/上下嵌套分屏布局、每个窗口打开的文件及其光标和滚动位置、后台缓冲区、当前焦点、左侧文件树是否打开、右侧大纲是否打开，以及文件树展开的目录和滚动位置。终端、fzf 和帮助浮窗属于临时界面，不会在下次启动时恢复。会话根目录在启动时锁定；打开个人帮助、终端或项目外文件不会覆盖当前项目的状态。状态保存在 `~/.local/state/nvim-nix/sessions`，不使用外部 Neovim 配置或插件。

推荐先进入项目目录再运行 `vim`，例如 `cd ~/work/Nanhu-V5-guanchuan && vim`。这样会恢复上次的中央文件、左侧目录树和右侧大纲。也可以从任意目录执行 `vim ~/work/profilecacheline`：明确指定的目录直接作为本次工作区，即使没有 `.git` 或构建标记，也不会恢复启动位置所属项目的会话；首次打开时同样会切换工作目录。若使用 `vim other.scala` 明确指定文件，则该文件优先；项目标记不存在时以文件所在目录为根。退出后仍会更新对应项目会话。

窗口尺寸按当前终端的列数和可用行数等比例恢复，运行中调整终端大小也会保持最近一次手动调整的比例。项目树和大纲首次打开默认各占约 15% 宽度，已保存的会话使用自己的比例；过小窗口受 Neovim 最小尺寸和整数行列限制。底部 `:` 命令区默认一行，不按旧屏幕的绝对尺寸拉高；输入长命令或显示消息时仍可临时展开。旧会话自动兼容，不必删除状态文件。

为保证目录树完全按上次的展开状态恢复，切换正文文件时不会自动展开其所在目录。需要在树中定位当前文件时，按 `<leader>E`。

如果不希望恢复某个项目，删除对应的状态文件即可；状态文件名是项目路径的 SHA-256 值。以具体文件启动时仍以命令行指定的文件为准，不会被旧会话覆盖。

`~/.local/state/nvim-nix/sessions/` 只保存这套独立 Neovim 的项目会话 JSON：打开的文件、光标/滚动位置、左右侧栏状态和文件树展开目录。它不是插件目录，也不是项目源代码；删除对应 JSON 只会让该项目下次从默认布局启动。
该目录位于仓库之外；其他人部署配置后，首次退出项目时会在各自机器上自动创建并保存会话。

使用 `:w`、`<leader>w` 或其他正常保存命令时，都会在写入前删除当前文件每一行的行尾空格和 Tab。Markdown 的两个空格硬换行也会被删除。

## Git 辅助

Git 仓库中会显示新增、修改、删除行的标记和行号高亮，并在当前行显示 blame 信息。`[h` / `]h` 跳到上一个/下一个变更块，`<leader>gp` 预览变更，`<leader>gb` 查看当前行完整 blame。`<leader>l` 使用 Fugitive 打开当前文件的完整 blame 列表，再按一次关闭该列表并保留正文窗口。

## LSP、补全和语法

打开支持的语言文件后自动启动 LSP。普通模式下：`Ctrl-Enter` 跳转定义，`Ctrl-Space` 查找引用；另外保留 `gd`、`gr`、`gD`、`gi`、`K` 和 `<leader>rn`。插入模式补全使用 `↑`/`↓` 选择、`Tab` 确认、`Ctrl-Space` 手动弹出、`Ctrl-e` 关闭。

Treesitter 负责语法高亮；`:LspInfo` 查看 LSP 连接，`:Inspect` 查看 Treesitter 节点。

光标使用高对比的亮黄色：普通/可视模式为方块，插入模式为竖线，替换模式为横线；各模式都配置了闪烁，即使光标停在空格或 Tab 上也能看到其位置。终端若不支持闪烁控制，光标仍保留高对比色。

## Markdown 图片

`snacks.nvim` 已启用图片文档功能，但不会自动弹出预览。把光标放在 `![说明](图片路径)` 上按 `<leader>i` 打开浮动图片；再次按 `<leader>i` 关闭。`:checkhealth snacks` 可检查终端和图片依赖。图片路径相对于 Markdown 文件目录。

在 Kitty 中也支持直接查看 Markdown 的 Mermaid 图：把光标放在 ` ```mermaid ` 代码块内部，普通模式按 `<leader>mm` 打开浮动图片，再按一次关闭；`<leader>i` 也可切换图片或 Mermaid 预览。预览只覆盖当前正文窗口，不会遮挡文件树、右侧大纲或相邻代码分屏；图片会按窗口大小缩放。需要主动按键才会显示预览，移动光标不会自动弹窗。本地使用 Nix 固定的 Mermaid CLI 12.0.0、Chromium、ELK 布局及 Neo 明暗主题，不依赖网页预览插件内置的 Mermaid；图内配置可以覆盖默认布局。首次渲染需要启动本地 Chromium，图片缓存在专用 Neovim 缓存目录中。其他终端需支持 Kitty 图片协议。

## Markdown 整篇预览

打开 `.md` 文件后按 `<leader>mp`，`markdown-preview.nvim` 会使用系统默认浏览器打开渲染后的整篇文档；再次按 `<leader>mp` 关闭预览服务。预览包含标题、列表、表格、代码块、任务列表、链接和图片，编辑或保存文件后浏览器会自动刷新。预览只监听本机 `127.0.0.1`，不会向局域网开放。

也可以直接使用 `:MarkdownPreview`、`:MarkdownPreviewStop` 和 `:MarkdownPreviewToggle`。该命令只对 Markdown 缓冲区启用。预览启动后，地址显示在当前 Markdown 窗口底部的状态栏中，鼠标左键单击地址即可重新打开浏览器，无需 Ctrl；也可按 `<leader>mo` 打开或重新打开当前文档的预览。原来的命令区 `Preview page: ...` 只是普通提示文字，不是可点击控件。

## 终端和其他命令

鼠标选中正文会进入 Visual 模式。按 `<leader>c` 可将选区复制到系统剪贴板，然后可在终端、浏览器等外部程序粘贴。Nix 环境包含 X11 的 `xclip` 和 Wayland 的 `wl-copy` 剪贴板提供程序。普通模式下的 `<leader>cv` 仍用于复制当前文件的绝对路径。

已启用 `autoread`。当磁盘文件被外部程序修改且当前缓冲区没有未保存修改时，重新聚焦 Vim、切换缓冲区或短暂停留后会自动执行 `checktime` 并重新读取文件；当前缓冲区有未保存内容时不会静默覆盖。

按 `<leader>tt` 打开浮动 shell，运行 `ls`、`make`、`git status` 等简单命令。终端中的 `Esc` 会传给正在运行的程序；按 `Ctrl-]` 回到外层普通模式，再按 `<leader>tt` 关闭浮窗。

也可以使用 Neovim 原生按键：先按 `Ctrl-\`，松开后再按 `Ctrl-n`，退出终端输入模式并保留 shell 运行。然后用 `Ctrl-w k` 切到上方文档，或 `Ctrl-w w` 轮流切换窗口；回到终端窗口按 `i` 继续输入命令。普通模式下的窗口切换按键不会显示在命令行中。

需要完整的交互式 shell（例如执行 `git commit`）时输入 `:shell`（本配置将其映射为 `:Shell`），会在底部打开终端分屏。提交信息编辑完成后用 `:wq` 退出编辑器，回到 shell 后输入 `exit`，终端分屏会自动关闭并回到原 Neovim 窗口。Neovim 本身不提供 Vim 的 `:shell` 命令。`VIMINIT` 在本配置启动时被清除，避免系统 Vim 误执行 Neovim 的 Lua 配置。

## LSP 服务器

当前包含 Nix、Lua、Shell、C/C++、Python、Rust、Markdown、HTML、CSS、JSON、TypeScript/JavaScript、Scala 和 Go 的服务器。
Java、C#、PHP、Ruby、Zig、Verilog/SystemVerilog、YAML 和 TOML 当前已配置 Treesitter 语法高亮，但尚未安装对应 LSP，因此这些语言暂时没有跨文件跳转、语义诊断和 LSP 补全。

| 语言 | 服务器与项目要求 |
| --- | --- |
| C / C++ | `clangd`，开启后台索引和 clang-tidy。项目应提供 `compile_commands.json`，包含真实的头文件路径和编译参数；CMake 项目可用 `cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON` 生成。其他构建目录可在 `.clangd` 中设置 `CompileFlags.CompilationDatabase`。 |
| Scala / Chisel | `nvim-metals` + `metals`。自动识别 Mill、SBT、Gradle、Maven 和 BSP；同一项目同时存在 `build.sc` 与 `build.sbt` 时优先 Mill。Mill 项目用固定的项目 Mill 版本导出 Bloop 构建配置，以便生成跨文件引用所需的 SemanticDB。首次打开自动导入构建，也可执行 `:MetalsImportBuild` 手动重导。Chisel 按 Scala 语义索引。 |
| Lua | `lua-language-server`，支持普通 Lua 文件。项目可用 `.luarc.json` / `.luarc.jsonc` 指定运行时和库；本配置目录没有这类文件时自动识别 Neovim 的 LuaJIT 和 `vim` API。 |
| Nix / Shell / Python / Rust / Go | 分别使用 `nil`、`bash-language-server`、`pyright`、`rust-analyzer`、`gopls`。项目根目录由对应语言的常见项目文件或 `.git` 判断。 |
| Markdown / HTML / CSS / JSON | 分别使用 `marksman` 和 VS Code language servers，提供文档符号、补全、诊断及可用的跳转能力。 |
| JavaScript / TypeScript | `typescript-language-server`，识别 `package.json`、`tsconfig.json`、`jsconfig.json` 或 `.git`。 |

把光标放在函数或符号名称上，`gd` 跳到定义，`gr` 列出引用，`<leader>ci` 列出调用者，`<leader>co` 列出被调用函数。`gd` / `Ctrl-Enter` 只查 LSP 定义：唯一结果直接跳转，多处定义列出候选，未连接或无结果时只提示。需要全文搜索时按 `<leader>g`。`gr` 在没有可用的引用服务时仍回退到项目文本搜索。结果列表用 `Enter` 打开，`:copen` 重新打开列表。调用层级是否可用取决于服务器。`:LspInfo` 查看连接，`:checkhealth vim.lsp` 查看启动问题。
当前 LuaLS 不提供调用层级接口，Lua 中用 `gr` 查找调用位置；`<leader>ci` / `<leader>co` 用于支持该接口的服务器。

引用/调用列表用 `:cclose` 关闭，或在列表中按 `q`；`:copen` 可重新打开。`:LspInfo` 打开 LSP 健康检查，`:MetalsLog` 打开当前项目的 `.metals/metals.log`，跳到日志末尾；日志窗口按 `q` 关闭，用 `:edit!` 重新加载最新内容。`:messages` 查看 Neovim 收到的提示。普通模式 `Ctrl-Space` 同时兼容终端发送的 `Ctrl-@`；`Ctrl-Enter` 需要终端支持独立传输这个组合键，否则使用 `gd`。

所有已安装 Treesitter parser 的常用语言均使用统一的高对比配色，区分关键字、类型、函数、字符串、数字、参数、成员和注释；LSP 语义类型与语法高亮保持一致。语法高亮不依赖项目构建导入是否成功。

Metals 能连接但跳转不完整时，先执行 `:MetalsLog`。可用 `:MetalsInfo` 查看当前工作区和构建服务器，`:MetalsRunDoctor` 检查导入状态，`:MetalsImportBuild` 重新导入构建。若 Mill 项目仍连 Mill BSP，执行 `:MetalsSwitchBsp` 并选择 Bloop；若旧索引已损坏，用 `:MetalsResetWorkspace` 清理工作区并重建。`.metals/` 和 `.bloop/` 是项目级生成状态，重置后首次导入可能花几分钟。如果日志中出现 `BSP server ... compile Compilation failed`，说明项目构建目标自身有编译错误，需先修复相关源码。

Mill 的构建文件比 `.bloop` 配置新时，先在后台导出 Bloop 配置，再启动 Metals。若 BSP 记录的是 Nix 内部文件 `.mill-wrapped`，则使用同目录、同版本的 `mill` 启动脚本。若出现 `Failed to connect with build server`，先看 `:MetalsLog`；确认导出完成后执行 `:MetalsRestartMetals`，或退出后重新进入。`gd` 有时能在索引未完成时猜到定义，但 `gr` 必须等相关 target 编译并生成 SemanticDB；如果日志报告 `Compilation failed`，先修复报错源码。
