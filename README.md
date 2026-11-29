# 上海迪士尼排队计时 App

原生 SwiftUI iOS App（iOS 17.0+，iPhone only），帮你在上海迪士尼记录每个项目的排队时间。

## 功能

- **排队列表**：18 个真实项目，按园区，分组显示（探险岛、宝藏湾、梦幻世界、明日世界、迪士尼·皮克斯玩具总动员、奇想花园）。
- **开始排队**：点一个项目就开始计时，同一时间只能排一个项目；正在排队的项目行内实时显示时:分:秒，每秒刷新。
- **结束排队**：正在排队的项目点开有大计时器和“结束排队”按钮，点结束就保存一条记录（项目名、园区、开始时间、结束时间、排队时长）。
- **已玩记录**：按时间倒序列出所有记录，显示日期和时长，可左滑删除、可一键清空；顶部有统计：玩了几个项目、累计排队多久、平均排队时长、最长的一次。
- **本地保存**：记录和正在排队的会话都存在本地（UserDefaults + Codable JSON），重启 App 后计时继续（用开始时间推算）。

只用 Foundation + SwiftUI，没有 SwiftData，没有第三方库。

## 怎么编译出 IPA

本机（Muse 的电脑）是 Linux，没有 Xcode，**不能在这里编译**。编译在 GitHub Actions 的免费 macOS runner 上进行：

1. 把整个 `disney-queue-app/` 推到 GitHub 仓库（main 分支），仓库里已有 `.github/workflows/ios-unsigned-ipa.yml`。
2. 推代码就会自动触发编译，也可以在 GitHub 的 Actions 页手动点 Run workflow。
3. 编完在 Actions 那次运行里下载 artifact `unsigned-ipa`，里面就是 `.ipa`。

工程名和 scheme 都是 `ShanghaiDisneyQueue`，bundle ID 是 `com.stznxln.ShanghaiDisneyQueue`，workflow 里这三项已经填好，不用再改。

## 重要：IPA 是未签名的

编出来的是**未签名**的 IPA，**不能直接安装**，需要你自己签名后才能装到手机上。签名办法和之前说的一样，由你自己来做。

## 文件一览

- `ShanghaiDisneyQueue/DisneyQueueApp.swift`：@main 入口
- `ShanghaiDisneyQueue/Models.swift`：项目、记录、园区数据、时长格式化
- `ShanghaiDisneyQueue/QueueStore.swift`：排队会话、记录、计时、持久化
- `ShanghaiDisneyQueue/ContentView.swift`：两个 Tab（排队 / 已玩记录）、详情大计时器
- `ShanghaiDisneyQueue/Assets.xcassets/`：AppIcon、AccentColor
- `ShanghaiDisneyQueue.xcodeproj/project.pbxproj`：手写 Xcode 工程文件
- `.github/workflows/ios-unsigned-ipa.yml`：云端未签名编译 workflow
