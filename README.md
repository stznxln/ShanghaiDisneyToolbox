# 上海迪士尼工具箱

原生 SwiftUI iOS App（iOS 17.0+，iPhone only），上海迪士尼一站式轻量工具：排队计时只是其中一项功能。

工程名、scheme 和产品名是 `ShanghaiDisneyToolbox`，主屏幕显示名是“迪士尼工具箱”，编出的 IPA 是 `ShanghaiDisneyToolbox.ipa`。

**注意：bundle ID 已改成 `com.stznxln.ShanghaiDisneyToolbox`**，手机会把它当成一个全新的 App，旧版本 App 里的排队记录、打卡、消费等本地数据不会自动带过来（旧 App 也会继续留在手机上，需要手动删除）。UserDefaults 的 key 前缀仍是 `shanghaiDisneyQueue.*`，只是 key 的名字，没影响。

## 功能：5 个 Tab

- **排队**：18 个真实项目，按 6 个园区，分组显示（探险岛、宝藏湾、梦幻世界、明日世界、迪士尼·皮克斯玩具总动员、奇想花园）。每个项目显示类型、身高要求、刺激程度（温和/中等/刺激）、游玩时长。点一个项目就开始计时，同一时间只能排一个项目；正在排队的项目行内实时显示时:分:秒，每秒刷新，行内有“停止并保存”按钮，点结束就保存一条记录（记录归属当前出行）。右上角“记录”打开已玩记录页，可按“本次出行 / 全部”筛选，顶部有统计（玩了几个项目、累计排队多久、平均排队时长、最长的一次），可左滑删除、可清空当前范围内的记录。
- **打卡**：打卡收集，顶部液态玻璃卡片显示已打卡 x/18 和进度条。按园区列出全部 18 个项目，已打卡的显示徽章和照片缩略图。点一个项目打开打卡页：可改打卡日期、写一句话备注、从相册选照片或直接拍照、删除照片；已打卡的可以更新或取消打卡。**结束一次排队后，该项目会自动打卡**（没有照片和备注时不会覆盖你之前手动加的照片和备注）。打卡是终身收集，不按出行分。
- **行程**：支持多次出行。顶部可以切换出行（Menu 列出全部出行 + 新建出行）、看当前出行的液态玻璃卡片（日期、距出发天数、日票/年卡、关联的年卡、预算），可以编辑或删除这次出行（至少保留一次出行）。每个出行有自己的今日计划（把想玩的项目加进来，拖动排序、打勾完成、左滑删除）和出发清单（默认带身份证/门票、充电宝、雨衣、水杯、防晒霜、纸巾/湿巾，可自己加、打勾、删除）。新建出行时可以选日票或年卡（年卡可关联一张已添加的年卡）、设预算。
- **记账**：按当前出行记账。顶部液态玻璃卡片显示总花费、预算（预算存在当前出行上，点“设预算”可改）、还剩多少钱，以及按分类的小计（餐饮/门票/纪念品/交通/住宿/其他）。记录按日期倒序分组，左滑删除。点 + 记一笔：金额（必须大于 0）、分类、消费地点（先选地点类型：餐厅/商店/项目/酒店/交通/其他，再选地点名称：餐厅和商店有常用地点预设，选“自定义”可以自己填）、日期、备注、照片（从相册选或直接拍照，比如拍小票）。
- **年卡**：可选项，没有年卡、日票出行完全不用管它。可以添加幻彩珍珠卡（¥1399）、星光宝石卡（¥2759）、无限钻石卡（¥4399）或自定义年卡（价格为参考，可修改），记录持卡人、开始/结束日期（默认一年）。每张卡显示剩余天数（快到期或已过期标红）、入园次数、每次平均成本、回本进度（按参考单日票 ¥475 算入园价值）。点进卡片可以记录入园（同一天只记一次）、查看入园日期列表、编辑或删除年卡。

## 多次出行的数据迁移

升级到多出行版本后，第一次打开 App 会自动做一次迁移，只做一次：

- 根据旧的单次出行日期（`shanghaiDisneyQueue.plan.tripDate`）和旧预算（`shanghaiDisneyQueue.budget`）生成一次默认出行“我的第一次出行”，设为当前出行；
- 之前已有的计划、清单、消费记录（没有出行归属的）归到这次出行；
- 之前已有的排队记录没有出行归属，在已玩记录里只在“全部”里出现；
- 打卡收集不受影响，还是终身的。

## 液态玻璃与主题

- 用 iOS 27 SDK 编译（GitHub Actions 用 xcode-27 runner，Xcode 27.1），部署目标仍是 iOS 17.0。系统 TabBar、导航栏、弹窗在 iOS 26/27 上会自动渲染成液态玻璃。
- App 里打卡进度、记账统计、出行卡片、年卡卡片用了 `liquidGlassCard()`（`GlassEffect.swift`）：iOS 26+ 用 `.glassEffect(.regular, in: RoundedRectangle)`，旧系统回退到 material 背景，`#available` 守卫保证 iOS 17 也能编译。
- 主题色是系统蓝（AccentColor 0.000 / 0.478 / 1.000）。破坏性按钮（停止排队、删除）仍是红色。

## 数据怎么存：全部只在本地

- 排队记录、打卡、消费、行程、清单、年卡、出行都存在本地（UserDefaults + Codable JSON），重启 App 后不会丢。
- 照片存在本机 Documents 里：打卡照片在 `Documents/CheckinPhotos/`，消费照片在 `Documents/ExpensePhotos/`，都是 JPEG。删除打卡或消费记录时，对应的照片文件也会一起删掉。照片不会上传。
- 相机和相册权限文案（已写进工程配置）：拍照“拍照记录消费小票或游玩照片，仅保存在本机，不会上传。”；选照片“选择照片作为打卡或消费记录的配图，仅保存在本机，不会上传。”
- 项目的身高要求、刺激程度、游玩时长是凭经验填的参考值，不是官方数据，入园时以现场标识为准。年卡价格和回本参考单日票价（¥475）也是参考值。

只用 Foundation + SwiftUI + PhotosUI + UIKit，没有 SwiftData，没有第三方库，没有联网。

## 怎么编译出 IPA

本机（Muse 的电脑）是 Linux，没有 Xcode，**不能在这里编译**。编译在 GitHub Actions 的免费 macOS runner 上进行：

1. 把整个 `disney-queue-app/` 推到 GitHub 仓库（main 分支），仓库里已有 `.github/workflows/ios-unsigned-ipa.yml`（xcode-27 runner，Xcode 27.1）。
2. 推代码就会自动触发编译，也可以在 GitHub 的 Actions 页手动点 Run workflow。
3. 编完在 Actions 那次运行里下载 artifact `unsigned-ipa`，里面就是 `.ipa`。

工程名和 scheme 都是 `ShanghaiDisneyToolbox`，bundle ID 是 `com.stznxln.ShanghaiDisneyToolbox`，workflow 里这三项已经填好，不用再改。仓库本身改名（ShanghaiDisneyQueue → ShanghaiDisneyToolbox）需要另外在 GitHub 上操作。

## 重要：IPA 是未签名的

编出来的是**未签名**的 IPA，**不能直接安装**，需要你自己签名后才能装到手机上。签名办法和之前说的一样，由你自己来做。

## 文件一览

- `ShanghaiDisneyToolbox/DisneyQueueApp.swift`：@main 入口，创建并注入 6 个 store
- `ShanghaiDisneyToolbox/Models.swift`：项目（含身高/刺激程度/时长）、记录、打卡、消费、行程/清单、出行、年卡、园区数据、消费地点预设、时长格式化
- `ShanghaiDisneyToolbox/QueueStore.swift`：排队会话、记录（带出行归属）、计时、持久化
- `ShanghaiDisneyToolbox/CollectionStore.swift`：打卡收集、持久化、删打卡时删照片
- `ShanghaiDisneyToolbox/ExpenseStore.swift`：消费记录（按出行）、预算（旧单次预算仅作迁移读取）、按分类统计、持久化
- `ShanghaiDisneyToolbox/PlanStore.swift`：今日计划、出发清单（按出行）、持久化
- `ShanghaiDisneyToolbox/TripStore.swift`：多次出行、当前出行、迁移默认出行、持久化
- `ShanghaiDisneyToolbox/PassStore.swift`：年卡、入园记录、剩余天数、回本、持久化
- `ShanghaiDisneyToolbox/ImageStore.swift`：照片存到 Documents（JPEG 0.8）、读取、删除
- `ShanghaiDisneyToolbox/CameraPicker.swift`：相机拍照（UIImagePickerController）
- `ShanghaiDisneyToolbox/GlassEffect.swift`：液态玻璃卡片（iOS 26+ glassEffect，旧系统回退）
- `ShanghaiDisneyToolbox/ContentView.swift`：5 个 Tab、排队列表/详情大计时器、已玩记录（本次出行/全部）
- `ShanghaiDisneyToolbox/CollectionView.swift`：打卡收集页、打卡详情（日期/备注/照片）
- `ShanghaiDisneyToolbox/ExpenseViews.swift`：记账页（预算在当前出行上）、记一笔（金额/分类/地点/照片）
- `ShanghaiDisneyToolbox/PlanView.swift`：行程页（出行切换/卡片、今日计划、出发清单）、添加项目
- `ShanghaiDisneyToolbox/TripViews.swift`：新建/编辑出行表单（日期、票种、关联年卡、预算）
- `ShanghaiDisneyToolbox/PassViews.swift`：年卡列表/卡片/详情、记录入园、添加/编辑年卡
- `ShanghaiDisneyToolbox/Assets.xcassets/`：AppIcon、AccentColor（系统蓝）
- `ShanghaiDisneyToolbox.xcodeproj/project.pbxproj`：手写 Xcode 工程文件
- `.github/workflows/ios-unsigned-ipa.yml`：云端未签名编译 workflow（xcode-27，Xcode 27.1）
