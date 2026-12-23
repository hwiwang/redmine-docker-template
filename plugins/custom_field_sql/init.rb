Redmine::Plugin.register :custom_field_sql do
  name 'Redmine SQL Custom Field Label plugin'
  author 'Hui Wang (original by Alexey Smirnov)'
  description 'This is a plugin for Redmine which adds SQL type to Custom Fields'
  version '2.9.1'
  url 'https://github.com/hwiwang/custom_field_sql'
  author_url 'https://github.com/hwiwang'
end

require_relative 'lib/custom_sql_search_hook'
require_relative 'lib/custom_field_sql/custom_fields/formats/sql'

Rails.application.config.to_prepare do
  CustomField.safe_attributes(
    'sql',
    'form_params',
    'search_by_click',
    'db_config',
    'strict_selection',
    'strict_error_message',
    'default_value',
    'multi_select'
  )
end
