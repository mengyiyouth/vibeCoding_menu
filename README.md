# Eat What

一个家庭菜单协作 iOS App。

## 当前进度

- 已完成产品设计文档
- 已搭好 SwiftUI 源码骨架
- 已实现本地数据模型、菜品库、日历选菜、每日菜单编辑
- 已创建 Xcode 工程 `EatWhat.xcodeproj`
- 已加入 Supabase 同步配置和手动同步入口

## 源码位置

- `EatWhatApp/EatWhatApp.swift`
- `EatWhatApp/Models/`
- `EatWhatApp/Store/`
- `EatWhatApp/Views/`
- `EatWhatApp/Utilities/`

## 说明

这个目录里现在已经有可直接打开的 Xcode 工程。你可以直接双击 `EatWhat.xcodeproj`，然后选择 `EatWhat` scheme 运行。

## 目标

- 你负责录入“会做的菜”
- 你老婆负责按日期挑选每天想吃的菜
- 你打开当天菜单就知道要做什么

## 角色

- 厨师：维护菜谱库，查看每天想做的菜
- 点菜人：按日期选择当天想吃的菜

## 核心体验

1. 先录入菜品，形成“会做的菜”列表
2. 每天在日历里点开某一天
3. 选择当天想吃的菜，可以选 1 道或多道
4. 厨师端看到按日期汇总的菜单

## 首版功能范围

- 菜品管理
- 日期菜单选择
- 当天菜单查看
- 菜品备注
- 菜品分类

## 不做的事

- 复杂的营养计算
- 购买清单自动生成
- 多家庭成员权限系统
- 云同步以外的社交功能

## 推荐技术方案

- UI：SwiftUI
- 数据：SwiftData，先本地存储
- 同步：后续可接 iCloud
- 架构：MVVM

## 信息结构

- 菜品库
- 日历
- 每日菜单
- 设置

## 页面列表

- 首页：今天吃什么
- 菜品库：新增、编辑、删除菜品
- 日历页：按日期选菜
- 菜单详情页：查看某天的选择结果
- 设置页：家庭成员、偏好、提醒

## 数据模型

- Dish：菜名、分类、备注、是否常做、是否停用
- MealPlan：日期、菜品列表、备注、创建时间、更新时间
- DishCategory：主食、荤菜、素菜、汤、凉菜、甜品、其他

## 用户流程

### 厨师

1. 打开 App
2. 新增一道菜
3. 填写菜名、分类、备注、做法提示
4. 保存到菜品库

### 点菜人

1. 打开某一天
2. 从菜品库里挑选想吃的菜
3. 可加备注，例如“少辣”“不要香菜”
4. 保存后当天菜单更新

### 厨师查看

1. 打开首页或日历
2. 查看当天/未来几天的菜单
3. 按菜单准备食材和做饭顺序

## MVP 页面草图

### 首页

- 顶部显示今天日期
- 中间显示今日已选菜品
- 底部快捷入口：新增菜品、选择今天菜单、查看日历

### 菜品库

- 列表展示所有菜
- 支持搜索
- 支持按分类筛选

### 日历页

- 上方月历
- 下方展示选中日期的菜单
- 点击日期进入编辑

### 菜单详情页

- 日期
- 菜品列表
- 备注
- 保存按钮

## 后续可加功能

- 常吃菜推荐
- 最近点菜历史
- 周菜单模板
- 自动提醒老婆点菜
- 导出采购清单

## 实现现状

- 首页：显示今日菜单和未来几天安排
- 菜品库：支持新增、编辑、删除、常做标记、搜索和分类筛选
- 日历页：支持按月查看日期、点选日期、编辑当天菜单
- 设置页：基础信息、Supabase 配置和手动同步
- 存储：本地 JSON 持久化 + Supabase 云端同步

## Supabase 同步配置

1. 在 Supabase 创建一个新项目。
2. 打开 Supabase 的 SQL Editor。
3. 执行 `docs/supabase-schema.sql`。
4. 打开 App 的设置页。
5. 填入 Project URL 和 anon public key。
6. 点击“生成家庭 ID 和 Token”。
7. 点击“保存 Supabase 配置”。
8. 点击“立即同步”。
9. 另一台手机填同一组 Project URL、anon key、家庭 ID 和 Token。

Project URL 和 anon public key 可以在 Supabase 项目的 `Project Settings > API` 里找到。
eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InV4dnZtZXZiZ250YnplbXFwYXlzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODEwOTE3NDksImV4cCI6MjA5NjY2Nzc0OX0.24RcIfs0YqfomqPfZK4bdisxJwY2uytHvymXR9VvbEM

https://uxvvmevbgntbzemqpays.supabase.co