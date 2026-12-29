# pdf2excel

使用 **Blood 语言**（0.0.25）编写的 PDF 转 Excel（`.xlsx` / `.csv`）命令行工具。

## 功能与架构

| 模块 | 文件 | 职责 |
|---|---|---|
| `model` | `model.blood` | 配置、输出格式、提取模式、`Sheet` 结构、统一错误 `AppError` |
| `extract` | `extract.blood` | PDF 页码解析、纯 Blood `pdf` 包提取、`pdftotext`（TSV/布局/原始流）提取 |
| `table` | `table.blood` | TSV 坐标词聚类成行、按 x 锚点聚类成列；layout 文本沟槽/空格切分 |
| `xlsx` | `xlsx.blood` | 纯 Blood 直接生成 OOXML `.xlsx`（`zip` 包 Deflate 压缩，内联字符串、数值单元格、首行加粗冻结、自动列宽） |
| `csv` | `csv.blood` | RFC 4180 CSV 转义、UTF-8 BOM、可选分页注释头 |
| CLI | `main.blood` | 参数解析、单文件与目录批量转换、错误提示与退出码 |

**双层提取策略：**
1. **默认 `auto` 模式**：本机装有 Poppler 的 `pdftotext` 时，使用 `-tsv` 精确坐标重建表格行列，完整支持中文 CID/ToUnicode 字体；未安装 `pdftotext` 时自动回退到纯 Blood 内置 `pdf` 包引擎。
2. **纯 Blood `pure` 模式**：完全不调用任何外部命令，直接由 Blood 代码解析 PDF 交叉引用表、对象流、Flate 解码并提取文本，适合简单单字节字体的 PDF。

## 原生 macOS 图形界面（纯 Blood 实现）

GUI 完全由 Blood 编写（`pkg/ui` 原生窗口 + Metal 渲染 + CoreText 苹方字体 + `ui.desktop` 系统文件对话框与通知），无需 Python / SwiftUI 运行时：

```sh
# 直接启动 GUI（纯 Blood 窗口）
./pdf2excel

# 或启动 GUI 并预加载指定 PDF
./pdf2excel --gui

# 打包 macOS 应用「PDF转Excel.app」（图标、PDF 关联、双击/右键打开方式/拖拽到图标）
./macos/build-app.sh
open ./PDF转Excel.app
```

界面功能：
- **窗口内直接拖放**：直接把一个或多个 PDF（或文件夹）拖进窗口任意位置即可加入队列并自动生成首页预览（拖入时顶部显示「松开鼠标加入队列」提示）。
- **队列管理**：添加 PDF（可多选）、添加文件夹批量转换、读取剪贴板中的 PDF 文件路径；点击队列项切换。
- **首页预览**：自动调用 `pdftoppm` 渲染选中 PDF 第一页为 PPM，在纯 Blood 内解析为 RGBA 并上传 Metal 纹理显示。
- **参数面板**：xlsx/csv 输出格式、5 种提取模式（auto/tsv/layout/raw/pure）、页码范围、密码、合并工作表、纯文本写入、首行样式、列宽与 BOM 开关，深/浅色主题切换。
- **非阻塞执行**：后台子进程依次转换队列，实时显示进度条与运行日志，支持一键取消；完成后发送 macOS 桌面通知，可一键「打开输出文件」或「在 Finder 中显示」。
- **应用入口**：`.app` 直接以 Blood 二进制作为主可执行文件（单进程、单 Dock 图标）。「打开文件」由编进 Blood 二进制的桥接代码（`native/drop_mac.m` 中的 `application:openFiles:`）直接接收，双击图标、右键「打开方式」或将 PDF 拖到 `.app` / Dock 图标都会复用同一个 Blood 窗口并自动载入 PDF。

## 构建与测试

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood check
blood test
blood build pdf2excel.main -o ./pdf2excel
```

## 使用方法

```sh
# 默认输出 report.xlsx（每页一个工作表）
./pdf2excel report.pdf

# 指定输出、提取模式与页码范围
./pdf2excel report.pdf -o out/report.xlsx --mode tsv --pages 1-3,5

# 导出 CSV（默认带 UTF-8 BOM，Excel 双击直接打开中文不乱码）
./pdf2excel report.pdf --csv -o data.csv

# 所有页合并到一个工作表
./pdf2excel report.pdf -o merged.xlsx                  # 默认合并为 1 个 sheet（自动去重后续页相同表头）
./pdf2excel report.pdf --split-sheets -o pages.xlsx    # 如需每页一个 sheet 可加 --split-sheets

# 目录批量转换（输出到 out_excel/）
./pdf2excel ./pdfs -o ./out_excel

# 完全不依赖外部程序（纯 Blood 内置引擎）
./pdf2excel simple.pdf --mode pure
```

所有参数可执行 `./pdf2excel --help` 查看。

## 限制说明

- 纯 Blood `pure` 引擎不支持 CIDFont/Type0/CJK `/ToUnicode` 字体解码及 AES/RC4 加密 PDF，遇到这类 PDF 请使用默认 `auto`/`tsv` 模式（自动调用 `pdftotext -upw` 处理）。
- 扫描版（纯图片）PDF 无文本层，本工具不做 OCR。
- `tsv` 模式对规则对齐表格效果最好；含大量跨列合并单元格或自由排版的文档可尝试 `--mode layout` 或 `--mode raw`。
