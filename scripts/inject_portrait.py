#!/usr/bin/env python3
"""把原版横版 Web 资源注入为「竖版」布局。

做法：在 assets/dist/index.html 的 </head> 前插入一段 <style>（竖版 CSS 覆盖）
和一段 <script>（给 body 打上 .portrait 类，让覆盖规则生效）。

不改 JS 逻辑、不改协议，只把横版布局改成竖版：
  - 原底部 Footer（横排 tab）→ 左侧固定竖栏
  - 原左侧 layout_slider → 隐藏
  - layoutContainer → 右移，避开左栏
"""
import sys
import re

STYLE = """
<style id="portrait-override">
/* ============ 竖版覆盖（华用智控 竖版） ============ */
/* 1. 左侧竖栏：原底部 Footer 改成固定竖栏 */
body.portrait .Footer[data-v-9c798f1b] {
  position: fixed !important;
  left: 0 !important;
  top: 0 !important;
  bottom: 0 !important;
  width: 84px !important;
  height: 100vh !important;
  z-index: 900 !important;
  background: rgba(0,0,0,.35) !important;
  overflow-y: auto !important;
  overflow-x: hidden !important;
  padding: 6px 0 !important;
  box-sizing: border-box !important;
}

/* 2. 竖栏容器改竖排 */
body.portrait .Footer .container[data-v-9c798f1b] {
  flex-direction: column !important;
  height: 100% !important;
  width: 100% !important;
  margin: 0 !important;
  overflow-y: auto !important;
  overflow-x: hidden !important;
}

/* 3. tab 列表改竖排（原为横排 scroll） */
body.portrait .pageContentList {
  position: static !important;
  left: auto !important;
  transform: none !important;
  flex-direction: column !important;
  align-items: stretch !important;
  overflow-x: hidden !important;
  overflow-y: auto !important;
  width: 100% !important;
  height: auto !important;
  display: flex !important;
  gap: 4px !important;
}

/* 4. 每个 tab 项占满竖栏宽度 */
body.portrait .homeContentBox {
  width: 100% !important;
  height: auto !important;
  min-height: 62px !important;
  flex-shrink: 0 !important;
}

/* 5. 两侧的总亮度/总速度按钮：贴到竖栏底部 */
body.portrait .PositionOfButtonsOnBothSides {
  position: static !important;
  width: 100% !important;
  display: flex !important;
  flex-direction: column !important;
  gap: 4px !important;
  padding: 4px !important;
  box-sizing: border-box !important;
}

/* 6. 主内容区右移，避开左侧竖栏 */
body.portrait .layoutContainer[data-v-a53d3191] {
  margin-left: 84px !important;
  width: calc(100% - 84px) !important;
  height: calc(100vh - 0px) !important;
  padding: 6px 0 !important;
}

/* 7. 原左侧 slider 菜单隐藏（竖版左栏已承担 tab） */
body.portrait .layout_slider[data-v-a53d3191] {
  display: none !important;
}

/* 8. 主区域占满剩余宽度 */
body.portrait .layout_main[data-v-a53d3191] {
  width: 100% !important;
  height: 100% !important;
  padding: 0 6px !important;
}
</style>
"""

SCRIPT = """
<script id="portrait-class">
/* 竖版：给 body 打 .portrait 类（SPA 会重建 DOM，用 MutationObserver 兜底） */
(function () {
  function mark() {
    if (document.body && !document.body.classList.contains('portrait')) {
      document.body.classList.add('portrait');
    }
  }
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', mark);
  } else {
    mark();
  }
  try {
    new MutationObserver(mark).observe(document.documentElement, {
      childList: true, subtree: true
    });
  } catch (e) {}

  /* ---- 强制竖版根字号：原版 jre() 用 视口宽/1200×16，430px 竖屏下仅 5.73px，
     导致整页缩成横版 36%。竖版固定根字号为 16px 基准，让 rem 尺寸按竖版正常渲染。 ---- */
  function fixRoot() {
    try {
      var html = document.getElementsByTagName('html')[0];
      if (html) {
        // 竖版：根字号固定 16px（不再随视口宽缩放）
        html.style.fontSize = '16px';
      }
    } catch (e) {}
  }
  fixRoot();
  // 覆盖原版 resize 监听：每次 resize 后再强制固定（延迟到原版 jre() 之后）
  window.addEventListener('resize', function () {
    setTimeout(fixRoot, 0);
    setTimeout(fixRoot, 50);
  });
  setInterval(fixRoot, 300);
})();
</script>
"""


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else \
        'app/src/main/assets/dist/index.html'
    html = open(path, encoding='utf-8').read()
    if 'portrait-override' in html:
        print('已注入过，跳过:', path)
        return
    # 在 </head> 前插入
    idx = html.rfind('</head>')
    if idx < 0:
        print('未找到 </head>，直接追加到末尾')
        html = html + STYLE + SCRIPT
    else:
        html = html[:idx] + STYLE + SCRIPT + html[idx:]
    open(path, 'w', encoding='utf-8').write(html)
    print('已注入竖版 CSS 到:', path)


if __name__ == '__main__':
    main()
