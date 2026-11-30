# 上海迪士尼工具箱

原生 SwiftUI iOS App（iOS 17.0+，iPhone only），上海迪士尼一站式轻量工具：排队计时只是其中一项功能。

工程名和 scheme 仍是 `ShanghaiDisneyQueue`，bundle ID 仍是 `com.stznxln.ShanghaiDisneyQueue`，没有改名。

## 功能：4 个 Tab

- **排队**：18 个真实项目，按 6 个园区，分组显示（探险岛、宝藏湾、梦幻世界、明日世界、迪士尼·皮克斯玩具总动员、奇想花园）。每个项目显示类型、身高要求、刺激程度（温和/中等/刺激）、游玩时长。点一个项目就开始计时，同一时间只能排一个项目；正在排队的项目行内实时显示时:分:秒，每秒刷新，行内有“停止并保存”按钮，点结束就保存一条记录。右上角“记录”打开已玩记录页（统计：玩了几个项目、累计排队多久、平均排队时长、最长的一次，可左滑删除、可一键清空）。
- **打卡**：打卡收集，顶部显示已打卡 x/18 和进度条。按园区列出全部 18 个项目，已打卡的显示徽章和照片缩略图。点一个项目打开打卡页：可改打卡日期、写一句话备注、从相册选照片或直接拍照、删除照片；已打卡的可以更新或取消打卡。**结束一次排队后，该项目会自动打卡**（没有照片和备注时不会覆盖你之前手动加的照片和备注）。
- **行程**：出行日期（可设为未定，定好后显示距出发还有几天）、今日计划（把想玩的项目加进来，拖动排序、打勾完成、左滑删除）、出发清单（默认带身份证/门票、充电宝、雨衣、水杯、防晒霜、纸巾/湿巾，可自己加、打勾、删除）。
- **记账**：顶部显示总花费、预算（默认 ¥2000，点“设预算”可改）、还剩多少钱，以及按分类的小计（餐饮/门票/纪念品/交通/住宿/其他）。记录按日期倒序分组，左滑删除。点 + 记一笔：金额（必须大于 0）、分类、消费地点（先选地点类型：餐厅/商店/项目/酒店/交通/其他，再选地点名称：餐厅和商店有常用地点预设，选“自定义”可以自己填）、日期、备注、照片（从相册选或直接拍照，比如拍小票）。

## 数据怎么存：全部只在本地

- 排队记录、打卡、消费、行程、清单都存在本地（UserDefaults + Codable JSON），重启 App 后不会丢。
- 照片存在本机 Documents 里：打卡照片在 `Documents/CheckinPhotos/`，消费照片在 `Documents/ExpensePhotos/`，都是 JPEG。删除打卡或消费记录时，对应的照片文件也会一起删掉。照片不会上传。
- 相机和相册权限文案（已写进工程配置）：拍照“拍照记录消费小票或游玩照片，仅保存在本机，不会上传。”；选照片“选择照片作为打卡或消费记录的配图，仅保存在本机，不会上传。”
- 项目的身高要求、刺激程度、游玩时长是凭经验填的参考值，不是官方数据，入园时以现场标识为准。

只用 Foundation + SwiftUI + PhotosUI + UIKit，没有 SwiftData，没有第三方库，没有联网。

## 怎么编译出 IPA

本机（Muse 的电脑）是 Linux，没有 Xcode，**不能在这里编译**。编译在 GitHub Actions 的免费 macOS runner 上进行：

1. 把整个 `disney-queue-app/` 推到 GitHub 仓库（main 分支），仓库里已有 `.github/workflows/ios-unsigned-ipa.yml`。
2. 推代码就会自动触发编译，也可以在 GitHub 的 Actions 页手动点 Run workflow。
3. 编完在 Actions 那次运行里下载 artifact `unsigned-ipa`，里面就是 `.ipa`。

工程名和 scheme 都是 `ShanghaiDisneyQueue`，bundle ID 是 `com.stznxln.ShanghaiDisneyQueue`，workflow 里这三项已经填好，不用再改。

## 重要：IPA 是未签名的

编出来的是**未签名**的 IPA，**不能直接安装**，需要你自己签名后才能装到手机上。签名办法和之前说的一样，由你自己来做。

## 文件一览

- `ShanghaiDisneyQueue/DisneyQueueApp.swift`：@main 入口，创建并注入 4 个 store
- `ShanghaiDisneyQueue/Models.swift`：项目（含身高/刺激程度/时长）、记录、打卡、消费、行程/清单、园区数据、消费地点预设、时长格式化
- `ShanghaiDisneyQueue/QueueStore.swift`：排队会话、记录、计时、持久化
- `ShanghaiDisneyQueue/CollectionStore.swift`：打卡收集、持久化、删打卡时删照片
- `ShanghaiDisneyQueue/ExpenseStore.swift`：消费记录、预算、按分类统计、持久化
- `ShanghaiDisneyQueue/PlanStore.swift`：出行日期、今日计划、出发清单、持久化
- `ShanghaiDisneyQueue/ImageStore.swift`：照片存到 Documents（JPEG 0.8）、读取、删除
- `ShanghaiDisneyQueue/CameraPicker.swift`：相机拍照（UIImagePickerController）
- `ShanghaiDisneyQueue/ContentView.swift`：4 个 Tab、排队列表/详情大计时器、已玩记录
- `ShanghaiDisneyQueue/CollectionView.swift`：打卡收集页、打卡详情（日期/备注/照片）
- `ShanghaiDisneyQueue/ExpenseViews.swift`：记账页、记一笔（金额/分类/地点/照片）
- `ShanghaiDisneyQueue/PlanView.swift`：行程页（日期/今日计划/出发清单）、添加项目
- `ShanghaiDisneyQueue/Assets.xcassets/`：AppIcon、AccentColor
- `ShanghaiDisneyQueue.xcodeproj/project.pbxproj`：手写 Xcode 工程文件
- `.github/workflows/ios-unsigned-ipa.yml`：云端未签名编译 workflow
