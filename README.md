# 茄子生活 iOS 内测分发

这是 `茄子生活` 的 iOS Ad Hoc 安装页，仅用于已加入 Apple Developer 描述文件的测试设备。

## 安装地址

使用 iPhone 自带的 Safari 打开：

https://chilewen.github.io/flutter_qiezi_dist/install.html

刚发布后如果页面版本没有更新，可以临时加版本参数绕过缓存：

```text
https://chilewen.github.io/flutter_qiezi_dist/install.html?v=6.0.4-2026112701
```

## 一键发布 OTA

发布脚本位于本仓库根目录：

```text
release_ota.sh
```

脚本默认读取 Flutter 工程：

```text
~/Desktop/code-git/flutter_qiezi
```

### 发布新版本

例如发布 `6.0.5`，构建号 `2026120401`：

```bash
cd ~/Desktop/code-git/flutter_qiezi_dist
./release_ota.sh 6.0.5 2026120401
```

脚本会自动完成：

1. 修改 Flutter 工程的 `pubspec.yaml` 版本号；
2. 执行 Ad Hoc IPA 打包；
3. 校验 Bundle ID、版本号、构建号和签名；
4. 复制 IPA 到本仓库；
5. 生成对应的 manifest；
6. 更新 `index.html` 和 `install.html`；
7. 提交并推送到 GitHub。

### Flutter 工程在其他路径

```bash
./release_ota.sh 6.0.5 2026120401 \
  --project-root /path/to/flutter_qiezi
```

### 常用参数

只预览，不修改文件：

```bash
./release_ota.sh 6.0.5 2026120401 --dry-run
```

只提交到本地，不推送：

```bash
./release_ota.sh 6.0.5 2026120401 --no-push
```

跳过打包，直接使用现有 IPA：

```bash
./release_ota.sh 6.0.5 2026120401 --skip-build
```

允许覆盖已经存在的同版本文件：

```bash
./release_ota.sh 6.0.5 2026120401 --force
```

## 版本规则

`pubspec.yaml` 中的版本格式：

```yaml
version: 6.0.5+2026120401
```

manifest 中的版本格式：

```xml
<key>bundle-version</key>
<string>6.0.5.2026120401</string>
```

资源类型必须是：

```xml
<key>kind</key>
<string>software-package</string>
```

## 注意事项

- 只有 UDID 已加入 Ad Hoc 描述文件的设备才能安装。
- 新增测试设备后，需要在 Apple Developer 后台更新设备列表并重新生成描述文件。
- 描述文件更新后必须重新签名并上传新的 IPA，不能只替换安装页。
- 每次发布建议使用新的版本化文件名，避免 GitHub Pages 和 Safari 命中旧缓存。
- 私有仓库的 Release 资源不能匿名下载，因此本仓库需要保持公开。
- 构建号每次必须增加，否则 iOS 可能认为没有新版本。
