#!/usr/bin/env bash
set -euo pipefail

# 茄子生活 iOS Ad Hoc OTA 一键发布脚本
# 用法：./release_ota.sh 6.0.5 2026120401
# 可选：--project-root /path/to/flutter_qiezi --skip-build --no-push --force --dry-run

VERSION=""
BUILD=""
PROJECT_ROOT="${PROJECT_ROOT:-$HOME/Desktop/code-git/flutter_qiezi}"
SKIP_BUILD=0
PUSH=1
FORCE=0
ALLOW_DIRTY=0
DRY_RUN=0

APP_BUNDLE_ID="com.tcgroup.eetop"
APP_TITLE="茄子生活"
DIST_OWNER_REPO="chilewen/flutter_qiezi_dist"

usage() {
  cat <<'USAGE'
用法：
  ./release_ota.sh <版本号> <构建号> [选项]

示例：
  ./release_ota.sh 6.0.5 2026120401

参数：
  <版本号>                 例如 6.0.5
  <构建号>                 例如 2026120401，必须是纯数字

选项：
  --project-root <路径>    Flutter 工程路径，默认 ~/Desktop/code-git/flutter_qiezi
  --skip-build             跳过 flutter build，直接使用现有 IPA
  --no-push                只提交到本地分发仓库，不执行 git push
  --force                  允许覆盖已存在的同版本 IPA 和 manifest
  --allow-dirty            允许分发仓库存在未提交修改
  --dry-run                只检查并打印执行计划，不修改文件
  -h, --help               显示帮助
USAGE
}

die() {
  printf '错误：%s\n' "$*" >&2
  exit 1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project-root)
      [[ $# -ge 2 ]] || die "--project-root 需要路径参数"
      PROJECT_ROOT="$2"
      shift 2
      ;;
    --skip-build)
      SKIP_BUILD=1
      shift
      ;;
    --no-push)
      PUSH=0
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    --allow-dirty)
      ALLOW_DIRTY=1
      shift
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --*)
      die "未知参数：$1"
      ;;
    *)
      if [[ -z "$VERSION" ]]; then
        VERSION="$1"
      elif [[ -z "$BUILD" ]]; then
        BUILD="$1"
      else
        die "参数过多：$1"
      fi
      shift
      ;;
  esac
done

[[ -n "$VERSION" && -n "$BUILD" ]] || {
  usage
  exit 1
}

[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "版本号格式应为 6.0.5"
[[ "$BUILD" =~ ^[0-9]+$ ]] || die "构建号必须是纯数字，例如 2026120401"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIST_REPO="$SCRIPT_DIR"
[[ -d "$PROJECT_ROOT" ]] || die "Flutter 工程不存在：$PROJECT_ROOT"
PROJECT_ROOT="$(cd "$PROJECT_ROOT" && pwd)"
cd "$PROJECT_ROOT"

command -v flutter >/dev/null 2>&1 || die "未找到 flutter 命令"
command -v python3 >/dev/null 2>&1 || die "未找到 python3"
command -v plutil >/dev/null 2>&1 || die "未找到 plutil"
command -v unzip >/dev/null 2>&1 || die "未找到 unzip"
command -v git >/dev/null 2>&1 || die "未找到 git"

[[ -f "$PROJECT_ROOT/pubspec.yaml" ]] || die "未找到 pubspec.yaml"
[[ -f "$PROJECT_ROOT/ios/ExportOptions.plist" ]] || die "未找到 ios/ExportOptions.plist"
[[ -d "$DIST_REPO/.git" ]] || die "分发仓库不存在或不是 Git 仓库：$DIST_REPO"

DIST_REPO="$(cd "$DIST_REPO" && pwd)"
DIST_BRANCH="$(git -C "$DIST_REPO" branch --show-current)"
[[ "$DIST_BRANCH" == "main" ]] || die "分发仓库当前分支是 $DIST_BRANCH，请先切换到 main"

DIST_REMOTE="$(git -C "$DIST_REPO" remote get-url origin 2>/dev/null || true)"
[[ "$DIST_REMOTE" == *"$DIST_OWNER_REPO"* ]] || die "分发仓库 origin 不是 $DIST_OWNER_REPO"

if [[ "$ALLOW_DIRTY" -eq 0 && -n "$(git -C "$DIST_REPO" status --porcelain)" ]]; then
  die "分发仓库存在未提交修改。请先处理，或加 --allow-dirty"
fi

IPA_NAME="qiezi-${VERSION}-${BUILD}.ipa"
MANIFEST_NAME="manifest-${VERSION}-${BUILD}.plist"
SOURCE_IPA="$PROJECT_ROOT/build/ios/ipa/flutter_qiezi.ipa"
DIST_IPA="$DIST_REPO/$IPA_NAME"
DIST_MANIFEST="$DIST_REPO/$MANIFEST_NAME"

if [[ "$DRY_RUN" -eq 1 ]]; then
  cat <<EOF
执行计划：
  工程目录：$PROJECT_ROOT
  分发仓库：$DIST_REPO
  版本：$VERSION
  构建号：$BUILD
  IPA：$DIST_IPA
  manifest：$DIST_MANIFEST
  安装页：$DIST_REPO/install.html
  是否打包：$([[ "$SKIP_BUILD" -eq 0 ]] && echo 是 || echo 否)
  是否推送：$([[ "$PUSH" -eq 1 ]] && echo 是 || echo 否)
EOF
  exit 0
fi

printf '==> 更新 pubspec.yaml 版本：%s+%s\n' "$VERSION" "$BUILD"
python3 - "$PROJECT_ROOT/pubspec.yaml" "$VERSION+$BUILD" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
version = sys.argv[2]
text = path.read_text()
new_text, count = re.subn(r'^version:[ \t]*\S+[ \t]*$', f'version: {version}', text, count=1, flags=re.MULTILINE)
if count != 1:
    raise SystemExit('未在 pubspec.yaml 中找到 version 字段')
path.write_text(new_text)
PY

if [[ "$SKIP_BUILD" -eq 0 ]]; then
  printf '==> 开始构建 Ad Hoc IPA\n'
  flutter build ipa --release --export-options-plist=ios/ExportOptions.plist
else
  printf '==> 已跳过构建，使用现有 IPA\n'
fi

[[ -f "$SOURCE_IPA" ]] || die "未找到 IPA：$SOURCE_IPA"

printf '==> 校验 IPA 版本信息\n'
INFO_TMP="$(mktemp "${TMPDIR:-/tmp}/qiezi-info.XXXXXX.plist")"
APP_TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/qiezi-app.XXXXXX")"
trap 'rm -r "$INFO_TMP" "$APP_TMP_DIR" 2>/dev/null || true' EXIT

unzip -q "$SOURCE_IPA" -d "$APP_TMP_DIR"
APP_PATH="$(find "$APP_TMP_DIR/Payload" -maxdepth 1 -type d -name '*.app' -print -quit)"
[[ -n "$APP_PATH" ]] || die "IPA 中未找到 App 包"
APP_INFO_PATH="$APP_PATH/Info.plist"
[[ -f "$APP_INFO_PATH" ]] || die "IPA 中未找到 App Info.plist"

BUNDLE_ID="$(plutil -extract CFBundleIdentifier raw -o - "$APP_INFO_PATH")"
SHORT_VERSION="$(plutil -extract CFBundleShortVersionString raw -o - "$APP_INFO_PATH")"
BUNDLE_VERSION="$(plutil -extract CFBundleVersion raw -o - "$APP_INFO_PATH")"

printf '    Bundle ID：%s\n' "$BUNDLE_ID"
printf '    Short Version：%s\n' "$SHORT_VERSION"
printf '    Build Version：%s\n' "$BUNDLE_VERSION"

[[ "$BUNDLE_ID" == "$APP_BUNDLE_ID" ]] || die "Bundle ID 不匹配：$BUNDLE_ID"
[[ "$SHORT_VERSION" == "$VERSION" ]] || die "IPA 版本号不匹配：$SHORT_VERSION，期望 $VERSION"
[[ "$BUNDLE_VERSION" == "$BUILD" ]] || die "IPA 构建号不匹配：$BUNDLE_VERSION，期望 $BUILD"

if command -v codesign >/dev/null 2>&1; then
  printf '==> 校验 IPA 签名\n'
  codesign --verify --deep --strict "$APP_PATH" >/dev/null 2>&1 || die "IPA 签名校验失败"
fi

if [[ -e "$DIST_IPA" && "$FORCE" -eq 0 ]]; then
  die "IPA 已存在：$DIST_IPA。如需覆盖请加 --force"
fi
if [[ -e "$DIST_MANIFEST" && "$FORCE" -eq 0 ]]; then
  die "manifest 已存在：$DIST_MANIFEST。如需覆盖请加 --force"
fi

printf '==> 复制 IPA 到分发仓库\n'
cp "$SOURCE_IPA" "$DIST_IPA"

printf '==> 生成 manifest：%s\n' "$MANIFEST_NAME"
cat > "$DIST_MANIFEST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>items</key>
  <array>
    <dict>
      <key>assets</key>
      <array>
        <dict>
          <key>kind</key>
          <string>software-package</string>
          <key>url</key>
          <string>https://cdn.jsdelivr.net/gh/${DIST_OWNER_REPO}@main/${IPA_NAME}</string>
        </dict>
      </array>
      <key>metadata</key>
      <dict>
        <key>bundle-identifier</key>
        <string>${APP_BUNDLE_ID}</string>
        <key>bundle-version</key>
        <string>${VERSION}.${BUILD}</string>
        <key>kind</key>
        <string>software</string>
        <key>title</key>
        <string>${APP_TITLE}</string>
        <key>subtitle</key>
        <string>Ad Hoc 内测版 ${VERSION} (${BUILD})</string>
      </dict>
    </dict>
  </array>
</dict>
</plist>
EOF

plutil -lint "$DIST_MANIFEST" >/dev/null

printf '==> 更新安装页\n'
python3 - "$DIST_REPO/index.html" "$VERSION" "$BUILD" "$MANIFEST_NAME" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
version, build, manifest = sys.argv[2:5]
text = path.read_text()

text, version_count = re.subn(
    r'(<span class="version-value">)[^<]*(</span>)',
    rf'\g<1>{version} · {build}\g<2>',
    text,
    count=1,
)
if version_count != 1:
    raise SystemExit('未在 index.html 中找到版本展示区域')

text, link_count = re.subn(
    r'itms-services://\?action=download-manifest&amp;url=https://chilewen\.github\.io/flutter_qiezi_dist/manifest-[^"]+\.plist',
    f'itms-services://?action=download-manifest&amp;url=https://chilewen.github.io/flutter_qiezi_dist/{manifest}',
    text,
    count=1,
)
if link_count != 1:
    raise SystemExit('未在 index.html 中找到 OTA 安装链接')

path.write_text(text)
PY

cp "$DIST_REPO/index.html" "$DIST_REPO/install.html"
cp "$DIST_MANIFEST" "$DIST_REPO/manifest.plist"
cp "$DIST_MANIFEST" "$DIST_REPO/manifest.xml"

IPA_SHA256="$(shasum -a 256 "$DIST_IPA" | awk '{print $1}')"

printf '==> 提交分发仓库\n'
git -C "$DIST_REPO" add \
  "$IPA_NAME" \
  "$MANIFEST_NAME" \
  "index.html" \
  "install.html" \
  "manifest.plist" \
  "manifest.xml"

git -C "$DIST_REPO" commit -m "OTA ${VERSION} (${BUILD})"

if [[ "$PUSH" -eq 1 ]]; then
  printf '==> 推送到 GitHub\n'
  git -C "$DIST_REPO" push origin main
else
  printf '==> 已跳过推送\n'
fi

cat <<EOF

========================================
OTA 发布完成
========================================
版本：${VERSION}
构建号：${BUILD}
IPA SHA256：${IPA_SHA256}

安装页：
https://chilewen.github.io/flutter_qiezi_dist/install.html?v=${VERSION}-${BUILD}

主页面：
https://chilewen.github.io/flutter_qiezi_dist/?v=${VERSION}-${BUILD}

manifest：
https://chilewen.github.io/flutter_qiezi_dist/${MANIFEST_NAME}

IPA：
https://cdn.jsdelivr.net/gh/${DIST_OWNER_REPO}@main/${IPA_NAME}

提示：GitHub Pages 和 jsDelivr 可能有缓存，首次打开请带 ?v=${VERSION}-${BUILD}。
EOF
