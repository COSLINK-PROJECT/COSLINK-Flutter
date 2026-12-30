---
name: COSLINK 纸墨青
description: "COSLINK 的克制编辑风移动界面：暖纸底色、墨色文字、单一深青强调色。内容先于容器，标题承担层级，细线代替卡片堆叠；用一致的间距与圆角把服务、作品、预约与沟通收进同一套秩序里。"
colors:
  primary: "#1B5147"
  accent: "#1B5147"
  light:
    canvas: "#F7F7F2"
    surface: "#FFFFFF"
    surface-soft: "#F1F3ED"
    ink: "#17231F"
    body: "#2B3934"
    meta: "#5D6D66"
    faint: "#8A9891"
    hairline: "#E2E8DF"
    accent-soft: "#E7F0E9"
    accent-strong: "#143D36"
    on-accent: "#F6FAF4"
    danger: "#B2473F"
    amber: "#A66A1C"
  dark:
    canvas: "#101815"
    surface: "#17221E"
    surface-soft: "#1D2A25"
    ink: "#EDF3EC"
    body: "#D4DFD7"
    meta: "#A0B0A7"
    faint: "#73857B"
    hairline: "#2B3A33"
    accent-soft: "#223B33"
    accent-strong: "#0C1512"
    on-accent: "#F2F8F0"
    danger: "#E18A81"
    amber: "#D6A45D"
typography:
  display: { fontFamily: PingFang SC, fontSize: 30px, fontWeight: 700, lineHeight: 1.15, letterSpacing: -0.7px }
  title: { fontFamily: PingFang SC, fontSize: 22px, fontWeight: 700, lineHeight: 1.2, letterSpacing: -0.4px }
  card-title: { fontFamily: PingFang SC, fontSize: 17px, fontWeight: 600, lineHeight: 1.3, letterSpacing: -0.2px }
  body: { fontFamily: PingFang SC, fontSize: 15px, fontWeight: 400, lineHeight: 1.55 }
  secondary: { fontFamily: PingFang SC, fontSize: 13px, fontWeight: 400, lineHeight: 1.45 }
  label: { fontFamily: PingFang SC, fontSize: 12px, fontWeight: 600, lineHeight: 1.2, letterSpacing: 0.1px }
rounded:
  small: 10px
  control: 12px
  field: 12px
  card: 18px
  media: 16px
  pill: 999px
spacing:
  xxs: 2px
  xs: 4px
  sm: 8px
  md: 12px
  base: 16px
  lg: 20px
  xl: 24px
  xxl: 32px
  xxxl: 48px
motion:
  press: 120ms
  state: 180ms
  panel: 260ms
  travel: 420ms
  curve: "cubic-bezier(.22,.8,.2,1)"
---

# COSLINK · 纸墨青

## 方向

参考 Apple HIG 的层级与安全区、Material 3 的断点和标准布局、Fluent 2 的 4px 邻近原则、Carbon 的留白层级、Atlassian 的三段间距、Ant Design 的 8 倍数秩序；以 stringers「Noon Underscore」的编辑式排版为视觉校准：白色纸面、墨色标题、细线分隔、唯一强调色。

不把每个内容装进卡片。页面是「纸」，区块之间靠留白和细线；只有需要边界的内容（可点列表项、表单、媒体、预约记录）才使用白底圆角。大标题承担层级，说明文字退到灰绿；不使用装饰性渐变、发光、渐变文字或图标底块。

## 项目覆盖

- **品牌**：保留 COSLINK 深青（#1B5147 附近），但把原先深绿大面积横幅收敛为单色页头/小面积强调；保留既有功能、文案、路由与用户数据。
- **中文**：优先 PingFang SC / 系统无衬线；以字重与字号对比表达层级，标题 ≤2 行，避免 1–2 字孤行。
- **形态**：主按钮 48 高、圆角 12；卡片 18；媒体 16；输入框 12；胶囊仅用于标签/筛选。卡片不使用投影，细描边 + 极浅底色分层。
- **底部**：五栏底栏保留悬浮胶囊与毛玻璃，但降低装饰层数；内容底部保留足够安全留白。宽屏（≥840）切换为左侧导航轨，正文列收敛到 720/760。
- **动效**：按压 120ms 轻微收缩；状态过渡 180ms；面板/分段切换 260ms；页面切换 FadeForwards；底栏指示器 420ms 缓动；遵守系统减少动效设置。
- **状态**：加载用骨架/细进度线；空态与错误态用一个图标 + 一句说明 + 单一行动，不堆叠装饰。
