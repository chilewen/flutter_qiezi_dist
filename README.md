# 茄子生活 iOS 内测分发

这是 `茄子生活` 的 iOS Ad Hoc 安装页，仅用于已加入 Apple Developer 描述文件的测试设备。

## 安装地址

使用 iPhone 自带的 Safari 打开：

https://chilewen.github.io/flutter_qiezi_dist/

## 发布新版本

1. 在 Flutter 工程中更新 `pubspec.yaml` 的版本号。
2. 使用 Ad Hoc 方式导出 IPA：

   ```bash
   flutter build ipa --release --export-options-plist=ios/ExportOptions.plist
   ```

3. 在 GitHub 创建与版本对应的 Release，并上传 IPA，例如：

   ```text
   ios-6.0.4-2026112701/qiezi-6.0.4-2026112701.ipa
   ```

4. 将 IPA 放到仓库根目录，并更新 `manifest.xml` 中的 IPA 地址、`bundle-version` 和 `index.html` 中的版本号。
5. 提交并推送到 `main` 分支。

## 注意事项

- 只有 UDID 已加入 Ad Hoc 描述文件的设备才能安装。
- 新增测试设备后，需要在 Apple Developer 后台更新设备列表并重新生成描述文件。
- 描述文件更新后必须重新签名并上传新的 IPA，不能只替换安装页。
- 私有仓库的 Release 资源不能匿名下载，因此本仓库需要保持公开。
