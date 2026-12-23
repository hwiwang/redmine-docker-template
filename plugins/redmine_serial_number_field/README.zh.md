# Redmine Serial Number Field

[![Test](https://github.com/hwiwang/redmine_serial_number_field/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/hwiwang/redmine_serial_number_field/actions/workflows/test.yml)

[日本語](README.md) | [English](README.en.md) | [简体中文](README.zh.md)

为 Redmine 问题（Issue）自定义字段提供按指定格式自动生成流水号的功能。

> 本仓库 fork 自 [matsukei/redmine_serial_number_field](https://github.com/matsukei/redmine_serial_number_field)，并持续维护对 Redmine 5.x / 6.x / 7.x（Zeitwerk、Ruby 3.x）的支持。

## 功能特性

* 在问题自定义字段中提供“自动流水号”格式。
  * 自定义字段创建后，不可再编辑“正则表达式”格式定义。
  * 所有有权创建问题的用户均具备自动编号权限。
* 在新建或更新问题（包括批量操作）时，按指定格式自动分配流水号。
  * 按自定义字段维度连续编号；若同一自定义字段用于多个项目，则在所有关联项目中连续递增。
  * 仅在查看问题详情时显示流水号字段；新建或编辑表单中会自动隐藏该输入框。
* 支持自定义字段的基础功能，如问题筛选条件和全文搜索。

### 注意事项

#### 修改已编号问题的跟踪标签或项目时

* 如果目标跟踪标签或项目未关联该自定义字段，已分配的流水号将被删除。
* 如果目标跟踪标签或项目关联了同一个自定义字段，已分配的流水号保持不变。

#### 在工作流中设置自定义字段权限时

* 将自动流水号自定义字段设为“只读”会导致自动编号无法正常工作。

## 使用方法

1. 新建一个问题自定义字段。
2. 将“格式”设置为“自动流水号”。
3. 在“正则表达式”中填写流水号格式。
4. 如需用作筛选条件或搜索目标，请勾选对应选项。
5. 选择要启用自动编号的跟踪标签和项目。
6. 完成！
    * 新建问题时将自动分配流水号。
    * 已有问题在下次更新时将自动分配流水号。

## 截图

*管理 > 自定义字段 > 问题 > 自动流水号*

![usage.png](doc/images/usage.en.png)

*问题列表*

![issues.png](doc/images/issues.png)

## 支持版本

* Redmine 5.x / 6.x / 7.x (Ruby 3.x)

## 格式说明

| 日期来源 | 年份格式 | 财年 (4/1 - 3/31) | 正则表达式示例 | 生成结果示例 (2015-03-31) |
| --- | --- | --- | --- | --- |
| `Issue#created_on` | `yyyy` | 否 | `{yyyy}-{0000}` | `2015-0001` |
| ^ | `yy` | 否 | `{yy}-{0000}` | `15-0001` |
| ^ | `YYYY` | 是 | `{YYYY}-{0000}` | `2014-0001` |
| ^ | `YY` | 是 | `{YY}-{0000}` | `14-0001` |
| ^ | `ISO` | 否 | `{ISO}-{0000}` | `20150331-0001` |

* 合法示例
  * `{000000}` #=> `000001`
  * `ABC-{yy}-{00}` #=> `ABC-15-01`
* 非法示例
  * 结尾不是流水号数字格式
    * e.g. `ABC-{000}-{yy}`
  * 包含无效占位符
    * e.g. `{abc}-{yy}-{000}`

## 安装

1. 将插件克隆或解压到 Redmine 目录下的 `plugins/redmine_serial_number_field`。
2. `$ cd your_redmine_path/`
3. `$ bundle install`
4. 重启 Redmine。

## 致谢与维护

* 原作者：[Matsukei Co.,Ltd](http://www.matsukei.co.jp/)（[上游仓库](https://github.com/matsukei/redmine_serial_number_field)）
* Fork 维护者（Redmine 5.x / 6.x / 7.x 适配）：[@hwiwang](https://github.com/hwiwang)

## 许可证

[The MIT License](https://opensource.org/licenses/MIT)
