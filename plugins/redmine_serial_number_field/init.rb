Redmine::Plugin.register :redmine_serial_number_field do
  name 'Redmine Serial Number Field'
  author 'Matsukei Co.,Ltd (maintained by hwiwang)'
  description 'Add a format to be serial number in the specified format as a issue custom field.'
  version '4.1.0'
  requires_redmine version_or_higher: '5.0'
  url 'https://github.com/hwiwang/redmine_serial_number_field'
  author_url 'http://www.matsukei.co.jp/'
end

require_relative 'lib/serial_number_field'

# Redmine 5/6/7 PluginLoader runs init.rb via `load` inside a `to_prepare` block
# on both initial boot and development reloads.
SerialNumberField.setup!
