#!/usr/bin/env bash
# Adapt RedmineUP Tags plugin (Light version 2.0.14) for Redmine 7 (Rails 8 / Ruby 3.3+ / Zeitwerk).
# This script only applies compatibility patches to a user-downloaded copy of redmineup_tags
# and does not distribute any RedmineUP source code or proprietary assets.
set -euo pipefail

TARGET_DIR="${1:-./plugins/redmineup_tags}"

if [ ! -d "$TARGET_DIR" ]; then
  echo "Error: 目标目录不存在 -> $TARGET_DIR" >&2
  echo "用法: bash scripts/patch_redmineup_tags_r7.sh [plugins/redmineup_tags]" >&2
  exit 1
fi

echo "==> 目标插件目录: $TARGET_DIR"

ruby - "$TARGET_DIR" <<'RUBY'
require 'fileutils'

root = ARGV[0]

def patch_file(root, rel_path)
  full_path = File.join(root, rel_path)
  unless File.exist?(full_path)
    puts "[MISSING] #{rel_path}"
    return
  end

  original = File.read(full_path, encoding: 'UTF-8')
  updated = original.dup
  yield updated

  if updated != original
    File.write(full_path, updated, encoding: 'UTF-8')
    puts "[UPDATED] #{rel_path}"
  else
    puts "[UNCHANGED] #{rel_path}"
  end
end

# 1. config/routes.rb - 移除旧式 RedmineApp::Application.routes.draw 包装
patch_file(root, 'config/routes.rb') do |s|
  s.sub!(
    /RedmineApp::Application\.routes\.draw do\s*match 'auto_completes\/redmine_tags'.*?match '\/tags', controller: 'tags', action: 'destroy', via: :delete\s*end/m,
    <<~RUBY.chomp
      get 'auto_completes/redmine_tags', to: 'auto_completes#redmine_tags', as: 'auto_complete_redmine_tags'
      match '/tags/context_menu', to: 'tags#context_menu', as: 'tags_context_menu', via: [:get, :post]
      delete '/tags', to: 'tags#destroy'
    RUBY
  )
end

# 2. lib/redmineup_tags.rb - 统一 to_prepare 加载补丁、安全读取 settings、支持开发模式重载
patch_file(root, 'lib/redmineup_tags.rb') do |s|
  old_block = /(?:require_relative\s+['"]\.\/www_redmineplugins_cn['"]\s*\n+)?module RedmineupTags\b.*\z/m
  new_block = <<~RUBY
    module RedmineupTags
      def self.settings
        (Setting[:plugin_redmineup_tags] || {}).stringify_keys
      end

      def self.reloading_enabled?
        config = Rails.application.config
        if config.respond_to?(:enable_reloading)
          config.enable_reloading
        elsif config.respond_to?(:cache_classes)
          !config.cache_classes
        else
          Rails.env.development?
        end
      end

      def self.reset_reloaded_subclasses!
        if defined?(::QueryTagsColumn) && ::QueryTagsColumn.superclass != ::QueryColumn
          Object.send(:remove_const, :QueryTagsColumn)
        end

        if defined?(RedmineupTags::Patches::IssuePatch) &&
           RedmineupTags::Patches::IssuePatch.const_defined?(:TagsRelations, false) &&
           RedmineupTags::Patches::IssuePatch::TagsRelations.superclass != ::IssueRelation::Relations
          RedmineupTags::Patches::IssuePatch.send(:remove_const, :TagsRelations)
        end

        if defined?(RedmineupTags::Patches::TimeEntryPatch) &&
           RedmineupTags::Patches::TimeEntryPatch.const_defined?(:TagsRelations, false) &&
           RedmineupTags::Patches::TimeEntryPatch::TagsRelations.superclass != ::IssueRelation::Relations
          RedmineupTags::Patches::TimeEntryPatch.send(:remove_const, :TagsRelations)
        end
      end

      def self.apply_patches!(base_url = __dir__)
        reload_files = reloading_enabled?
        reset_reloaded_subclasses! if reload_files

        REDMINEUP_TAGS_PATCH_FILES.each do |file|
          path = File.join(base_url, file)
          if reload_files
            load("\#{path}.rb")
          else
            require(path)
          end
        end
      end
    end

    REDMINEUP_TAGS_HOOK_FILES = [
      'redmineup_tags/hooks/model_issue_hook',
      'redmineup_tags/hooks/views_context_menus_hook',
      'redmineup_tags/hooks/views_issues_hook',
      'redmineup_tags/hooks/views_layouts_hook',
      'redmineup_tags/hooks/views_reports_hook'
    ].freeze

    REDMINEUP_TAGS_PATCH_FILES = [
      'query_tags_column',
      'redmineup_tags/patches/add_helpers_for_issue_tags_patch',
      'redmineup_tags/patches/auto_completes_controller_patch',
      'redmineup_tags/patches/issue_patch',
      'redmineup_tags/patches/issue_query_patch',
      'redmineup_tags/patches/queries_helper_patch',
      'redmineup_tags/patches/time_entry_query_patch',
      'redmineup_tags/patches/time_report_patch',
      'redmineup_tags/patches/time_entry_patch',
      'redmineup_tags/patches/reports_controller_patch'
    ]

    if Redmine::Plugin.installed?(:redmine_agile) &&
       Gem::Version.new(Redmine::Plugin.find(:redmine_agile).version) >= Gem::Version.new('1.4.3') &&
       defined?(AGILE_VERSION_TYPE) && AGILE_VERSION_TYPE == 'PRO version'
      REDMINEUP_TAGS_PATCH_FILES << 'redmineup_tags/patches/agile_query_patch'
      REDMINEUP_TAGS_PATCH_FILES << 'redmineup_tags/patches/agile_versions_query_patch'
    end

    base_url = File.dirname(__FILE__)
    REDMINEUP_TAGS_HOOK_FILES.each { |file| require(File.join(base_url, file)) }

    Rails.application.config.to_prepare do
      RedmineupTags.apply_patches!(base_url)
    end
  RUBY
  s.sub!(old_block, new_block)
end

# 3. 清理已废弃的 require_dependency 并避免重复定义常量警告
%w[
  lib/query_tags_column.rb
  lib/redmineup_tags/patches/time_report_patch.rb
].each do |rel|
  patch_file(root, rel) do |s|
    s.gsub!(/^require_dependency\s+['"][^'"]+['"]\s*\n+/, '')
  end
end

patch_file(root, 'lib/redmineup_tags/patches/auto_completes_controller_patch.rb') do |s|
  s.gsub!(/^require_dependency\s+['"][^'"]+['"]\s*\n+/, '')
  s.sub!(/SORTING_FIELDS\s*=\s*\{/, 'SORTING_FIELDS ||= {')
end

# 4. lib/redmineup_tags/patches/queries_helper_patch.rb - 替换已移除的 search_for_file
patch_file(root, 'lib/redmineup_tags/patches/queries_helper_patch.rb') do |s|
  s.gsub!(/^require_dependency\s+.*\n/, '')
  s.gsub!(/ActiveSupport::Dependencies::search_for_file\('issue_queries_helper'\)/, 'defined?(IssueQueriesHelper)')
end

# 5. lib/redmineup_tags/patches/issue_patch.rb - 移除 require_dependency、修复 scope 与 SQL 排序
patch_file(root, 'lib/redmineup_tags/patches/issue_patch.rb') do |s|
  s.gsub!(/^require_dependency\s+'issue'\s*\n+/, '')
  s.sub!(
    /scope :on_project, lambda \{ \|project\|\s*project = project\.id if project\.is_a\? Project\s*\{ conditions: \["#\{Project\.table_name\}\.id=\?", project\] \}\s*\}/m,
    <<~RUBY.chomp
      scope :on_project, lambda { |project|
                  project = project.id if project.is_a?(Project)
                  where("\#{Project.table_name}.id = ?", project)
                }
    RUBY
  )
  s.sub!(
    /column = options\[:sort_by\] \|\| "#\{Redmineup::Tag\.table_name\}\.name"\s*order = options\[:order\] \|\| 'ASC'\s*scope\.order\("#\{column\} #\{order\}"\)/m,
    <<~RUBY.chomp
      allowed_columns = {
                  'name' => "\#{Redmineup::Tag.table_name}.name",
                  'count' => 'count',
                  'created_at' => 'created_at'
                }
                column = allowed_columns[options[:sort_by].to_s] || "\#{Redmineup::Tag.table_name}.name"
                order = options[:order].to_s.upcase == 'DESC' ? 'DESC' : 'ASC'
                scope.order(Arel.sql("\#{column} \#{order}"))
    RUBY
  )
  s.sub!(
    'all_tags.where("#{Issue.table_name}.project_id = #{project.id}")',
    'all_tags.where("#{Issue.table_name}.project_id = ?", project.id)'
  )
end

# 6. issue_query_patch.rb & time_entry_query_patch.rb - 修复 .uniq、FrozenError、tables 检查
%w[
  lib/redmineup_tags/patches/issue_query_patch.rb
  lib/redmineup_tags/patches/time_entry_query_patch.rb
].each do |rel|
  patch_file(root, rel) do |s|
    s.sub!("clauses = statement_without_redmine_tags || ''", "clauses = (statement_without_redmine_tags || '').dup")
    s.gsub!('issues.joins(:tags).uniq', 'issues.joins(:tags).distinct')
    s.sub!("ActiveRecord::Base.connection.tables.include?('queries')", "ActiveRecord::Base.connection.data_source_exists?('queries')")
  end
end

# 7. agile_query_patch.rb & agile_versions_query_patch.rb
patch_file(root, 'lib/redmineup_tags/patches/agile_query_patch.rb') do |s|
  s.gsub!('Issue.joins(:tags).uniq', 'Issue.joins(:tags).distinct')
end

patch_file(root, 'lib/redmineup_tags/patches/agile_versions_query_patch.rb') do |s|
  s.sub!(/(?<!defined\?\(AGILE_VERSION_TYPE\) && )AGILE_VERSION_TYPE == 'PRO version'/, "defined?(AGILE_VERSION_TYPE) && AGILE_VERSION_TYPE == 'PRO version'")
  s.gsub!(/^\s*require_dependency\s+'query'\s*\n+/, '')
end

# 8. app/controllers/issue_tags_controller.rb - 修复 render text: 与 rescue Exception
patch_file(root, 'app/controllers/issue_tags_controller.rb') do |s|
  s.sub!(/rescue Exception => e\s*puts e/, "rescue StandardError => e\n    Rails.logger.error(e)")
  s.sub!("render text: 'Tags updated.', layout: true", "render plain: 'Tags updated.', layout: true")
end

# 9. app/controllers/tags_controller.rb - 替换旧式动态 finder 与全量 mass-assignment
patch_file(root, 'app/controllers/tags_controller.rb') do |s|
  s.sub!(
    "tag = Redmineup::Tag.find_by_name(params_hash['name']) || Redmineup::Tag.create(params_hash)",
    "tag = Redmineup::Tag.find_by(name: params_hash['name']) || Redmineup::Tag.create(name: params_hash['name'])"
  )
end

# 10. app/helpers/tags_helper.rb - 增加 Redmine 7 Tabler SVG sprite_icon 兼容封装
patch_file(root, 'app/helpers/tags_helper.rb') do |s|
  unless s.include?('def tags_sprite_icon')
    s.sub!(
      "  include Redmineup::TagsHelper\n",
      <<~RUBY
          include Redmineup::TagsHelper

          def tags_sprite_icon(icon_name, label = nil, **options)
            if respond_to?(:sprite_icon)
              sprite_icon(icon_name, label, **options)
            else
              label.to_s
            end
          end
      RUBY
    )
  end
end

# 11. 视图模板适配 Redmine 7（运算符优先级、SVG 图标、data-confirm、全选复选框）
patch_file(root, 'app/views/issues/_tags_form.html.erb') do |s|
  s.sub!('<% if defined? form || defined? issues %>', '<% if defined?(form) || defined?(issues) %>')
end

patch_file(root, 'app/views/reports/_tags_simple.html.erb') do |s|
  s.sub!(
    '<%= link_to l(:label_details),',
    "<%= link_to tags_sprite_icon('zoom-in', l(:label_details), icon_only: true),"
  )
end

patch_file(root, 'app/views/tags/_manage_tags.html.erb') do |s|
  s.sub!(
    /<%= link_to image_tag\('toggle_check\.png'\), \{\},\s*:onclick => 'toggleIssuesSelection\(this\); return false;',\s*:title => "#\{l\(:button_check_all\)\}\/#\{l\(:button_uncheck_all\)\}" %>/m,
    <<~ERB.chomp
      <%= check_box_tag 'check_all', '', false, :class => 'toggle-selection',
                                  :title => "\#{l(:button_check_all)}/\#{l(:button_uncheck_all)}" %>
    ERB
  )
  s.sub!(
    '<%= link_to l(:button_edit), edit_tag_path(tag),',
    "<%= link_to tags_sprite_icon('edit', l(:button_edit)), edit_tag_path(tag),"
  )
  s.sub!(
    '<%= link_to l(:button_delete), tags_path(:ids => tag),',
    "<%= link_to tags_sprite_icon('del', l(:button_delete)), tags_path(:ids => tag),"
  )
  s.sub!(
    ':confirm => l(:text_are_you_sure),',
    ':data => { :confirm => l(:text_are_you_sure) },'
  )
end

patch_file(root, 'app/views/tags/context_menu.html.erb') do |s|
  s.sub!(
    '<%= link_to l(:button_edit), edit_tag_path(@tag),',
    "<%= link_to tags_sprite_icon('edit', l(:button_edit)), edit_tag_path(@tag),"
  )
  s.sub!(
    '<%= link_to l(:button_delete), tags_path(:ids => @tags.collect(&:id), :back_url => @back),',
    "<%= link_to tags_sprite_icon('del', l(:button_delete)), tags_path(:ids => @tags.collect(&:id), :back_url => @back),"
  )
end

# 12. assets/stylesheets/redmine_tags.css - 补全 Redmine 7 移除的基础背景图标样式
patch_file(root, 'assets/stylesheets/redmine_tags.css') do |s|
  s.sub!(
    '#admin-menu a.tags { background-image: url(../images/tag-icon.png);}',
    <<~CSS.chomp
      #admin-menu a.tags {
        background-image: url(../images/tag-icon.png);
        background-repeat: no-repeat;
        background-position: 0% 50%;
        background-size: 16px 16px;
        padding-left: 20px;
      }
    CSS
  )
  s.sub!(
    ".icon-tags { background-image: url(../images/tag-icon.png);}\n.icon-add-tags { background-image: url(../images/tag_blue_add.png);}",
    <<~CSS.chomp
      .icon-tags,
      .icon-add-tags {
        background-repeat: no-repeat;
        background-position: 0% 50%;
        background-size: 16px 16px;
        padding-left: 20px;
      }
      .icon-tags { background-image: url(../images/tag-icon.png); }
      .icon-add-tags { background-image: url(../images/tag_blue_add.png); }
    CSS
  )
end
RUBY

echo "==> 校验所有 .rb 文件语法..."
find "$TARGET_DIR/app" "$TARGET_DIR/lib" "$TARGET_DIR/config" -name '*.rb' ! -path '*/www_redmineplugins_cn/*' -print0 | xargs -0 -n1 ruby -c > /dev/null
echo "==> 完成：所有 Ruby 文件语法检查通过。"
